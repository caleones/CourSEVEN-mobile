import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart' as quill;
import 'package:flutter_quill/quill_delta.dart' show Delta;
import 'package:markdown/markdown.dart' as md;
import 'package:markdown_quill/markdown_quill.dart';

class ContentBlockMarkdownEditor extends StatefulWidget {
  final String initialText;
  final ValueChanged<String> onChanged;
  final VoidCallback onCancel;
  final ValueChanged<String> onSave;
  final bool isSaving;

  const ContentBlockMarkdownEditor({
    super.key,
    required this.initialText,
    required this.onChanged,
    required this.onCancel,
    required this.onSave,
    this.isSaving = false,
  });

  @override
  State<ContentBlockMarkdownEditor> createState() =>
      _ContentBlockMarkdownEditorState();
}

class _ContentBlockMarkdownEditorState
    extends State<ContentBlockMarkdownEditor> {
  late quill.QuillController _controller;
  final FocusNode _focusNode = FocusNode();
  final ScrollController _scrollController = ScrollController();
  final MarkdownToDelta _markdownToDelta = MarkdownToDelta(
    markdownDocument: md.Document(
      encodeHtml: false,
      extensionSet: md.ExtensionSet.gitHubFlavored,
    ),
  );
  final DeltaToMarkdown _deltaToMarkdown = DeltaToMarkdown();
  String _lastSerialized = '';

  @override
  void initState() {
    super.initState();
    _initializeController(widget.initialText);
  }

  @override
  void didUpdateWidget(covariant ContentBlockMarkdownEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialText != widget.initialText &&
        widget.initialText != _lastSerialized) {
      _lastSerialized = widget.initialText;
      _replaceController(widget.initialText);
    }
  }

  void _initializeController(String markdown) {
    _controller = quill.QuillController(
      document: _markdownToDocument(markdown),
      selection: const TextSelection.collapsed(offset: 0),
    );
    _lastSerialized = markdown;
    _controller.addListener(_handleEditorChanged);
  }

  void _replaceController(String markdown) {
    final oldController = _controller;
    oldController.removeListener(_handleEditorChanged);
    _controller = quill.QuillController(
      document: _markdownToDocument(markdown),
      selection: const TextSelection.collapsed(offset: 0),
    );
    _controller.addListener(_handleEditorChanged);
    oldController.dispose();
    setState(() {});
  }

  void _handleEditorChanged() {
    final serialized = _serializeMarkdown();
    if (serialized == _lastSerialized) {
      return;
    }
    _lastSerialized = serialized;
    widget.onChanged(serialized);
  }

  String _serializeMarkdown() {
    try {
      return _deltaToMarkdown.convert(_controller.document.toDelta());
    } catch (_) {
      return _controller.document.toPlainText();
    }
  }

  quill.Document _markdownToDocument(String markdown) {
    try {
      final delta = _normalizeDelta(_markdownToDelta.convert(markdown));
      return quill.Document.fromDelta(delta);
    } catch (_) {
      return quill.Document.fromDelta(_fallbackDelta(markdown));
    }
  }

  Delta _normalizeDelta(Delta delta) {
    if (delta.isEmpty) {
      return Delta()..insert('\n');
    }
    final lastValue = delta.last.value;
    final needsNewline = !(lastValue is String &&
        lastValue.isNotEmpty &&
        lastValue.endsWith('\n'));
    if (needsNewline) {
      delta.insert('\n');
    }
    return delta;
  }

  Delta _fallbackDelta(String markdown) {
    final safeText = markdown.isEmpty ? '\n' : '$markdown\n';
    return Delta()..insert(safeText);
  }

  void _handleCancel() {
    widget.onCancel();
  }

  void _handleSave() {
    final markdown = _serializeMarkdown();
    _lastSerialized = markdown;
    widget.onChanged(markdown);
    widget.onSave(markdown);
  }

  @override
  void dispose() {
    _controller.removeListener(_handleEditorChanged);
    _controller.dispose();
    _focusNode.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final borderColor = colorScheme.outlineVariant.withValues(alpha: 0.6);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Escribe usando la barra visual; se guardará como Markdown.',
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurface.withValues(alpha: 0.7),
              ),
        ),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: borderColor),
            color: colorScheme.surface,
          ),
          child: Column(
            children: [
              quill.QuillSimpleToolbar(controller: _controller),
              const Divider(height: 1),
              SizedBox(
                height: 320,
                child: quill.QuillEditor.basic(
                  controller: _controller,
                  focusNode: _focusNode,
                  scrollController: _scrollController,
                  config: const quill.QuillEditorConfig(
                    placeholder: 'Escribe contenido enriquecido…',
                    padding: EdgeInsets.all(16),
                    minHeight: 200,
                    maxHeight: 380,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            IconButton.filled(
              onPressed: widget.isSaving ? null : _handleCancel,
              style: IconButton.styleFrom(
                backgroundColor: Theme.of(context).colorScheme.error,
                foregroundColor: Theme.of(context).colorScheme.onError,
                minimumSize: const Size(52, 52),
              ),
              tooltip: 'Cancelar edición',
              icon: const Icon(Icons.close_rounded),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton.icon(
                onPressed: widget.isSaving ? null : _handleSave,
                icon: widget.isSaving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.save_rounded),
                label: Text(widget.isSaving ? 'GUARDANDO…' : 'GUARDAR'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

