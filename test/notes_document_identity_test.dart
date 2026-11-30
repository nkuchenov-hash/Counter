import 'package:counter/data/models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const text = NoteDocument(blocks: [
    NoteBlock(id: 'a', type: NoteBlockType.paragraph, text: 'Questions'),
  ]);
  test('new note has its own identity and creation time', () {
    final t0 = DateTime.utc(2026, 11, 29);
    final t1 = DateTime.utc(2026, 12, 1);
    final first = text.stampEdit(const NoteDocument(), t0, 'note-1');
    final read = NoteDocument.tryParse(notesDeltaJson: first.encode());
    final next = text.stampEdit(read, t1, 'ignored');
    expect(next.meta.noteId, 'note-1');
    expect(next.meta.createdAt, t0);
    expect(next.meta.updatedAt, t1);
    expect(next.meta.copyWith(pinned: true).noteId, 'note-1');
  });
  test('legacy note edit does not invent its creation date', () {
    final edited = text.stampEdit(text, DateTime.utc(2026, 12, 1), 'new');
    expect(edited.meta.createdAt, isNull);
    expect(edited.meta.noteId, 'new');
  });
}
