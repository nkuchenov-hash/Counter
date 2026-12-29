import 'package:counter/core/widgets/app_button.dart';
import 'package:counter/core/app_snackbar.dart';
import 'package:counter/data/database_service.dart';
import 'package:counter/data/models.dart';
import 'package:counter/l10n/dictionary.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

Future<void> showSharedNoteDialog(
  BuildContext context, {
  required String noteRowId,
  required String title,
  required NoteDocument document, required VoidCallback onEnabled,
}) => showDialog<void>(
  context: context,
  builder: (_) => _SharedNoteDialog(noteRowId: noteRowId, title: title, document: document, onEnabled: onEnabled),
);

class _SharedNoteDialog extends StatefulWidget {
  const _SharedNoteDialog({
    required this.noteRowId, required this.title, required this.document, required this.onEnabled,
  });
  final String noteRowId, title;
  final NoteDocument document;
  final VoidCallback onEnabled;

  @override
  State<_SharedNoteDialog> createState() => _SharedNoteDialogState();
}

class _SharedNoteDialogState extends State<_SharedNoteDialog> {
  SharedNoteLinks _links = const SharedNoteLinks();
  bool _busy = false;
  String? _error;

  String _t(String key) => t(currentLocale.value, key);

  @override
  void initState() {
    super.initState();
    _request();
  }

  Future<void> _request([String? action, bool editable = false]) async {
    if (_busy) return;
    setState(() { _busy = true; _error = null; });
    try {
      final result = await DatabaseService.instance.shareNoteLink(
        noteRowId: widget.noteRowId, action: action,
        title: widget.title, document: widget.document,
      );
      if (!mounted) return;
      setState(() => _links = result);
      if (result.active) widget.onEnabled();
      if (action == 'enable') await _copy(editable);
    } on SharedNoteException catch (e) {
      if (mounted) setState(() => _error = _t(e.status == 409
        ? 'notes_share_wait' : e.status == 400
        ? 'notes_share_unsupported' : 'notes_share_failed'));
    } catch (_) {
      if (mounted) setState(() => _error = _t('notes_share_failed'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _copy(bool edit) async {
    final link = edit ? _links.edit : _links.view;
    if (link == null) return;
    await Clipboard.setData(ClipboardData(text: link));
    if (mounted) AppSnack.show(_t('notes_share_copied'));
  }

  @override
  Widget build(BuildContext context) {
    final allowed = isShareableNoteDocument(widget.document);
    return AlertDialog(
      title: Text(_t('notes_share_title')),
      content: SingleChildScrollView(child: SizedBox(
        width: 340,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          Text(widget.title.isEmpty ? _t('notes_share_title') : widget.title,
            style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          Text(_t('notes_share_disclosure')),
          if (!allowed) ...[
            const SizedBox(height: 12),
            Text(_t('notes_share_unsupported'), style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ],
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ],
          const SizedBox(height: 18),
          AppButton.primary(label: _t('notes_share_edit'),
            loading: _busy, onPressed: _busy || !allowed ? null : () {
              if (_links.active) { _copy(true); } else { _request('enable', true); }
            }),
          const SizedBox(height: 8),
          AppButton.secondary(label: _t('notes_share_view'),
            onPressed: _busy || !allowed ? null : () {
              if (_links.active) { _copy(false); } else { _request('enable'); }
            }),
          if (_links.active) ...[
            const SizedBox(height: 12),
            AppButton.destructive(label: _t('notes_share_revoke'), onPressed: _busy ? null : () => _request('revoke')),
          ],
        ]),
      )),
      actions: [TextButton(onPressed: () => Navigator.pop(context), child: Text(_t('notes_share_close')))],
    );
  }
}
