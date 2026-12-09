import 'package:counter/data/models.dart';
import 'package:flutter/material.dart';

class DomNoteSurface extends StatelessWidget {
  const DomNoteSurface({super.key, required this.document, required this.title,
    required this.onDocumentChanged, required this.onClose});
  final NoteDocument document;
  final String title;
  final ValueChanged<NoteDocument> onDocumentChanged;
  final VoidCallback onClose;
  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
