import 'dart:convert';

import 'package:counter/data/models.dart';
import 'package:counter/data/pb_config.dart';
import 'package:http/http.dart' as http;

/// Guest links enter an isolated web shell before account bootstrap. The
/// fragment is never logged, sent as a URL parameter, or stored in preferences.
class SharedNoteGuestAccess {
  const SharedNoteGuestAccess(this.readKey, this.editKey);
  final String readKey;
  final String? editKey;
  static final _capability = RegExp(r'^[a-f0-9]{64}$');

  static bool isGuestUri(Uri uri) =>
      uri.path.endsWith('/shared-editor.html') ||
      uri.fragment.startsWith('shared-note=');
  static SharedNoteGuestAccess? parse(Uri uri) {
    if (!uri.fragment.startsWith('shared-note=')) return null;
    final Map<String, String> values;
    try {
      values = Uri.splitQueryString(uri.fragment);
    } on FormatException {
      return null;
    }
    final read = values['shared-note'] ?? '';
    final edit = values['edit'];
    if (!_capability.hasMatch(read) ||
        (edit != null && !_capability.hasMatch(edit)))
      return null;
    return SharedNoteGuestAccess(read, edit);
  }
}

/// Keep exact raw server blocks so a Flutter decode/encode cannot rewrite
/// unrelated fields or marks in a concurrent edit.
class SharedNoteGuestSnapshot {
  SharedNoteGuestSnapshot({required this.title, required this.rawDocument})
    : document = NoteDocument.tryParse(notesDeltaJson: jsonEncode(rawDocument));
  final String title;
  final Map<String, dynamic> rawDocument;
  final NoteDocument document;

  factory SharedNoteGuestSnapshot.fromJson(Map<String, dynamic> json) {
    final raw = json['document'];
    if (json['title'] is! String ||
        raw is! Map<String, dynamic> ||
        raw['format'] != kLifeOsNotesBlocksFormat ||
        raw['version'] != 2 ||
        raw['blocks'] is! List) {
      throw const SharedNoteGuestException(422);
    }
    return SharedNoteGuestSnapshot(
      title: json['title'] as String,
      rawDocument: raw,
    );
  }

  SharedNoteGuestSnapshot withDraft(String title, NoteDocument next) {
    final rawBlocks = <String, Map<String, dynamic>>{
      for (final item in rawDocument['blocks'] as List)
        (item as Map<String, dynamic>)['id'] as String: item,
    };
    final old = {for (final b in document.blocks) b.id: b};
    final blocks = <Map<String, dynamic>>[];
    for (final b in next.blocks) {
      final baseline = old[b.id];
      final raw = rawBlocks[b.id];
      blocks.add(
        baseline != null &&
                raw != null &&
                jsonEncode(baseline.toJson()) == jsonEncode(b.toJson())
            ? raw
            : b.toJson(),
      );
    }
    return SharedNoteGuestSnapshot(
      title: title,
      rawDocument: {
        'format': kLifeOsNotesBlocksFormat,
        'version': 2,
        'meta': {'shared': true},
        'blocks': blocks,
      },
    );
  }
}

class SharedNoteGuestReceipt {
  const SharedNoteGuestReceipt(this.submitted, this.current);
  final SharedNoteGuestSnapshot submitted;
  final SharedNoteGuestSnapshot current;
}

class SharedNoteGuestException implements Exception {
  const SharedNoteGuestException(this.status);
  final int status;
}

/// Capability-only transport; never imports or reads the authenticated Brain.
class SharedNoteGuestSession {
  SharedNoteGuestSession(this.access, {http.Client? client, Uri? apiRoot})
    : _client = client ?? http.Client(),
      _root = apiRoot ?? Uri.parse(kPocketBaseUrl);
  final SharedNoteGuestAccess access;
  final http.Client _client;
  final Uri _root;
  bool canEdit = false;
  Uri get _endpoint => _root.replace(
    path: '/api/lifeos/shared-note/${access.readKey}/document',
    query: null,
    fragment: null,
  );

  Future<SharedNoteGuestSnapshot> read() async => _decode(
    await _client.get(_endpoint).timeout(const Duration(seconds: 12)),
  );

  Future<SharedNoteGuestSnapshot> open() async {
    final snapshot = await read();
    if (access.editKey == null) return snapshot;
    try {
      final verified = await _post({'action': 'access'});
      canEdit = true;
      return verified;
    } on SharedNoteGuestException catch (error) {
      if (error.status != 403) rethrow;
      canEdit = false;
      return snapshot;
    }
  }

  Future<SharedNoteGuestReceipt> save(
    SharedNoteGuestSnapshot base,
    String title,
    NoteDocument document,
  ) async {
    if (!canEdit) throw const SharedNoteGuestException(403);
    final submitted = base.withDraft(title, document);
    final current = await _post({
      'action': 'save',
      'beforeTitle': base.title,
      'title': submitted.title,
      'before': base.rawDocument,
      'document': submitted.rawDocument,
    });
    return SharedNoteGuestReceipt(submitted, current);
  }

  Future<SharedNoteGuestSnapshot> _post(Map<String, dynamic> body) async =>
      _decode(
        await _client
            .post(
              _endpoint,
              headers: {'Content-Type': 'application/json'},
              body: jsonEncode({...body, 'editKey': access.editKey}),
            )
            .timeout(const Duration(seconds: 12)),
      );

  SharedNoteGuestSnapshot _decode(http.Response response) {
    if (response.statusCode != 200) {
      throw SharedNoteGuestException(response.statusCode);
    }
    final json = jsonDecode(utf8.decode(response.bodyBytes));
    if (json is! Map<String, dynamic>)
      throw const SharedNoteGuestException(422);
    return SharedNoteGuestSnapshot.fromJson(json);
  }

  void close() => _client.close();
}
