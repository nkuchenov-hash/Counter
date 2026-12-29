import 'dart:html' as html;

/// Warn only for an unacknowledged guest draft. Never persist the capability
/// or note contents in this browser's private account storage.
void Function() installSharedNoteUnloadGuard(bool Function() isDirty) {
  final subscription = html.window.onBeforeUnload.listen((event) {
    if (!isDirty()) return;
    event.preventDefault();
    if (event is html.BeforeUnloadEvent) event.returnValue = '';
  });
  return () {
    subscription.cancel();
  };
}
