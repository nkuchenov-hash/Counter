import 'dart:js_interop';
import 'package:counter/data/models.dart';
import 'package:counter/features/notes/notes_editor_document_controller.dart';
import 'package:flutter/material.dart';
import 'package:web/web.dart' as web;

/// Isolated architecture experiment: the DOM owns layout, scrolling, text
/// input and media. The real Life OS document controller owns mutations.
/// This is not a production editor and does not implement all formatting tools.
class DomNoteSurface extends StatefulWidget {
  const DomNoteSurface({super.key, required this.document, required this.title,
    required this.onDocumentChanged, required this.onClose});
  final NoteDocument document;
  final String title;
  final ValueChanged<NoteDocument> onDocumentChanged;
  final VoidCallback onClose;
  @override
  State<DomNoteSurface> createState() => _DomNoteSurfaceState();
}
class _DomNoteSurfaceState extends State<DomNoteSurface> {
  late final NotesEditorDocumentController _editor =
      NotesEditorDocumentController(widget.document);
  web.HTMLElement? _root;
  web.HTMLElement _el(String tag, String css, [String? text]) {
    final node = web.document.createElement(tag) as web.HTMLElement;
    node.style.cssText = css;
    if (text != null) node.textContent = text;
    return node;
  }
  void _changed(web.HTMLElement block, String id) {
    final value = block.innerText;
    final mutation = _editor.applyTextInput(id, value,
        TextSelection.collapsed(offset: value.length), preserveLineBreaks: true);
    if (mutation.changed && mounted) {
      // A test-only diagnostic confirms that the actual Dart model changed.
      _root?.setAttribute('data-model-last-block', id);
      _root?.setAttribute('data-model-last-text', _editor.blockById(id)?.effectiveText ?? '');
      widget.onDocumentChanged(_editor.document);
    }
  }
  void _mount(Object element) {
    final root = element as web.HTMLElement;
    _root = root;
    root.id = 'life-os-dom-note';
    root.style.cssText = 'box-sizing:border-box;width:100%;height:100%;overflow:auto;'
        'overscroll-behavior:contain;contain:layout paint style;scrollbar-width:thin;'
        'font:16px/1.48 Onest,system-ui,sans-serif;background:var(--paper);color:var(--ink);';
    final dark = Theme.of(context).brightness == Brightness.dark;
    root.style.setProperty('--paper', dark ? '#20232b' : '#ffffff');
    root.style.setProperty('--ink', dark ? '#f0f1f3' : '#20232b');
    root.style.setProperty('--line', dark ? '#42454d' : '#e1e4e9');
    final nav = _el('div','position:sticky;top:0;z-index:2;background:var(--paper);'
        'display:flex;justify-content:space-between;align-items:center;padding:12px 24px;');
    nav.appendChild(_el('span','font-size:13px;opacity:.65','DOM · эксперимент'));
    final close = _el('button','font:inherit;border:0;border-radius:50%;width:44px;height:44px;'
        'background:transparent;color:inherit;cursor:pointer','×');
    close.setAttribute('aria-label','Закрыть');
    close.addEventListener('click', ((web.Event _) { if (mounted) widget.onClose(); }).toJS);
    nav.appendChild(close);
    root.appendChild(nav);
    final content = _el('main','padding:8px 24px 110px;max-width:680px;margin:auto;');
    content.appendChild(_el('h1','font-size:28px;line-height:1.2;margin:8px 0 20px;',widget.title));
    int ordinal = 0;
    for (final block in _editor.visibleBlocks) {
      final item = _el('section','box-sizing:border-box;margin:7px 0;');
      item.setAttribute('data-block-id',block.id);
      if (block.type == NoteBlockType.image || block.type == NoteBlockType.drawing) {
        final raw = block.type == NoteBlockType.image ? block.imageData : block.drawingData;
        if (raw != null && raw.startsWith('data:image/')) {
          final image = web.document.createElement('img') as web.HTMLImageElement;
          image.src = raw;
          image.alt = block.caption ?? '';
          image.style.cssText = 'width:100%;max-height:300px;object-fit:contain;display:block;border-radius:10px;';
          item.appendChild(image);
        }
        if (block.caption != null) item.appendChild(_el('div','font-size:13px;opacity:.7;',block.caption));
      } else if (block.type == NoteBlockType.table) {
        final table = _el('table','width:100%;border-collapse:collapse;table-layout:fixed;');
        for (final row in block.table?.cells ?? const <List<String>>[]) {
          final tr = _el('tr','');
          for (final cell in row) {
            tr.appendChild(_el('td','border:1px solid var(--line);padding:8px;overflow-wrap:anywhere;',cell));
          }
          table.appendChild(tr);
        }
        item.appendChild(table);
      } else if (block.type == NoteBlockType.audio) {
        final audio = block.audio;
        if (audio != null && audio.dataUrl.startsWith('data:audio/')) {
          final player = web.document.createElement('audio') as web.HTMLAudioElement;
          player.src = audio.dataUrl;
          player.controls = true;
          player.preload = 'none';
          player.style.cssText = 'width:100%;';
          item.appendChild(player);
        }
        if (audio?.transcript != null) item.appendChild(_el('div','font-size:14px;opacity:.75;',audio!.transcript));
      } else if (block.type == NoteBlockType.divider) {
        item.appendChild(_el('hr','border:0;border-top:1px solid var(--line);margin:14px 0;'));
      } else if (block.hasText) {
        final isList = block.type == NoteBlockType.checklist ||
            block.type == NoteBlockType.bulletedList || block.type == NoteBlockType.numberedList;
        if (isList) {
          item.style.cssText += 'display:flex;align-items:flex-start;gap:10px;';
          if (block.type == NoteBlockType.checklist) {
            final check = web.document.createElement('input') as web.HTMLInputElement;
            check.type = 'checkbox'; check.checked = block.checked;
            check.style.cssText = 'width:19px;height:19px;margin:3px 0;';
            check.addEventListener('change', ((web.Event _) {
              final mutation = _editor.toggleChecklist(block.id, check.checked);
              if (mutation.changed && mounted) widget.onDocumentChanged(_editor.document);
            }).toJS);
            item.appendChild(check);
          } else {
            final marker = block.type == NoteBlockType.numberedList ? '${++ordinal}.' : '•';
            item.appendChild(_el('span','width:18px;flex-shrink:0;',marker));
          }
        }
        if (block.type != NoteBlockType.numberedList) ordinal = 0;
        final size = block.type == NoteBlockType.heading ? (block.level == 1 ? 25 : 19) : 16;
        final editable = _el('div','min-height:1.48em;min-width:0;flex:1;'
            'white-space:pre-wrap;overflow-wrap:anywhere;outline:none;font-size:${size}px;'
            '${block.type == NoteBlockType.heading ? 'font-weight:650;' : ''}'
            '${block.type == NoteBlockType.quote ? 'border-left:3px solid var(--line);padding-left:12px;font-style:italic;' : ''}');
        editable.setAttribute('contenteditable','plaintext-only');
        editable.setAttribute('role','textbox');
        editable.setAttribute('aria-label','Блок заметки');
        editable.setAttribute('data-edit-block',block.id);
        for (final run in block.effectiveRuns) {
          final marks = run.marks;
          final span = _el('span','${marks.bold ? 'font-weight:700;' : ''}'
              '${marks.italic ? 'font-style:italic;' : ''}'
              '${marks.underline || marks.strike ? 'text-decoration:${marks.underline ? 'underline ' : ''}${marks.strike ? 'line-through' : ''};' : ''}',run.text);
          editable.appendChild(span);
        }
        if (block.effectiveRuns.isEmpty) editable.textContent = block.effectiveText;
        editable.addEventListener('input', ((web.Event _) { if (mounted) _changed(editable,block.id); }).toJS);
        item.appendChild(editable);
      } else {
        item.appendChild(_el('div','font-size:14px;opacity:.65;',block.type.name));
      }
      content.appendChild(item);
    }
    root.appendChild(content);
  }
  @override
  Widget build(BuildContext context) => HtmlElementView.fromTagName(
    tagName: 'div', onElementCreated: _mount);
}
