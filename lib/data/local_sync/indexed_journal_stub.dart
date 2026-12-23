// Browser journal is never invoked by native clients.
typedef JournalValue = Map<String, Object?>;

class IndexedJournal {
  const IndexedJournal(this.name);
  final String name;

  Never _unsupported() => throw UnsupportedError('Browser IndexedDB only');

  Future<void> warmOpen() async => _unsupported();
  Future<JournalValue?> read(String store, String key) async => _unsupported();
  Future<T> transact<T>(String store, String key,
      Future<T> Function(JournalValue? current,
          Future<void> Function(JournalValue?) put) action) async => _unsupported();
}
