import 'package:counter/core/theme.dart';
import 'package:counter/data/models.dart';
import 'package:counter/data/plans/shared_note_guest_session.dart';
import 'package:counter/features/notes/note_editor_page.dart';
import 'package:counter/l10n/dictionary.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

/// The shared note is a guest-only route, before account restoration. It hosts
/// the production NoteEditorPage instead of creating another editor or scope.
class SharedNoteGuestApp extends StatefulWidget {
  const SharedNoteGuestApp({super.key, required this.access, this.session});
  final SharedNoteGuestAccess? access;
  final SharedNoteGuestSession? session;

  @override
  State<SharedNoteGuestApp> createState() => _SharedNoteGuestAppState();
}

class _SharedNoteGuestAppState extends State<SharedNoteGuestApp> {
  SharedNoteGuestSession? _session;
  SharedNoteGuestSnapshot? _snapshot;
  bool _loading = true;
  bool _unavailable = false;

  bool get _ru => currentLocale.value.startsWith('ru');

  @override
  void initState() {
    super.initState();
    _session =
        widget.session ??
        (widget.access == null ? null : SharedNoteGuestSession(widget.access!));
    if (_session == null) {
      _loading = false;
      _unavailable = true;
    } else {
      _open();
    }
  }

  Future<void> _open() async {
    if (mounted)
      setState(() {
        _loading = true;
        _unavailable = false;
      });
    try {
      final result = await _session!.open();
      if (mounted)
        setState(() {
          _snapshot = result;
          _loading = false;
        });
    } catch (e) {
      if (mounted)
        setState(() {
          _loading = false;
          _unavailable = e is SharedNoteGuestException && e.status == 404;
        });
    }
  }

  void _revoked() {
    if (mounted)
      setState(() {
        _snapshot = null;
        _unavailable = true;
        _loading = false;
      });
  }

  @override
  void dispose() {
    _session?.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final snapshot = _snapshot;
    return MaterialApp(
      title: 'LIFE OS',
      initialRoute: '/',
      debugShowCheckedModeBanner: false,
      locale: Locale(_ru ? 'ru' : 'en'),
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      supportedLocales: const [Locale('en'), Locale('ru')],
      theme: appLightTheme,
      darkTheme: appDarkTheme,
      themeMode: ThemeMode.system,
      home: snapshot != null && !_unavailable
          ? NoteEditorPage(
              task: PlanningTask(
                id: 0,
                title: snapshot.title,
                categoryId: 0,
                dateKey: '',
                notesDeltaJson: snapshot.document.encode(),
              ),
              initialDocument: snapshot.document,
              guestSession: _session,
              guestSnapshot: snapshot,
              onGuestUnavailable: _revoked,
            )
          : Scaffold(
              body: SafeArea(
                child: Center(
                  child: _loading
                      ? const CircularProgressIndicator()
                      : Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                _unavailable
                                    ? (_ru
                                          ? 'Заметка недоступна'
                                          : 'Note unavailable')
                                    : (_ru
                                          ? 'Не удалось открыть заметку'
                                          : 'Could not open the note'),
                              ),
                              if (!_unavailable)
                                TextButton(
                                  onPressed: _open,
                                  child: Text(_ru ? 'Повторить' : 'Retry'),
                                ),
                            ],
                          ),
                        ),
                ),
              ),
            ),
    );
  }
}
