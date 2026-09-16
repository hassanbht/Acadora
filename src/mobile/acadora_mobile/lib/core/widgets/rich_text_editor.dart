import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart';

/// Helper to parse raw string (either Delta JSON or plain text) into a Quill Document
Document parseQuillDocument(String? rawContent) {
  if (rawContent == null || rawContent.trim().isEmpty) {
    return Document();
  }

  final trimmed = rawContent.trim();
  if (trimmed.startsWith('[') && trimmed.endsWith(']')) {
    try {
      final dynamic decoded = jsonDecode(trimmed);
      if (decoded is List) {
        return Document.fromJson(decoded);
      }
    } catch (_) {
      // Fallback to plain text if JSON decoding fails
    }
  }

  // Fallback: Create document with plain text
  final doc = Document();
  doc.insert(0, rawContent);
  return doc;
}

/// Helper to serialize Quill Document into Delta JSON string
String encodeQuillDocument(Document doc) {
  return jsonEncode(doc.toDelta().toJson());
}

/// Helper to check if a content string is effectively empty
bool isQuillContentEmpty(String? rawContent) {
  if (rawContent == null || rawContent.trim().isEmpty) return true;
  final doc = parseQuillDocument(rawContent);
  return doc.toPlainText().trim().isEmpty;
}

/// A clean, beautiful Rich Text Editor with toolbar, designed for Persian & RTL
class AppRichTextEditor extends StatefulWidget {
  final String? initialContent;
  final String? labelText;
  final String? hintText;
  final String? helperText;
  final double minHeight;
  final ValueChanged<String>? onChanged;
  final FormFieldValidator<String>? validator;

  const AppRichTextEditor({
    super.key,
    this.initialContent,
    this.labelText,
    this.hintText,
    this.helperText,
    this.minHeight = 140,
    this.onChanged,
    this.validator,
  });

  @override
  State<AppRichTextEditor> createState() => AppRichTextEditorState();
}

class AppRichTextEditorState extends State<AppRichTextEditor> {
  late QuillController _controller;
  final FocusNode _focusNode = FocusNode();
  final ScrollController _scrollController = ScrollController();
  String? _errorText;

  @override
  void initState() {
    super.initState();
    final doc = parseQuillDocument(widget.initialContent);
    _controller = QuillController(
      document: doc,
      selection: const TextSelection.collapsed(offset: 0),
    );

    _controller.addListener(_handleContentChanged);
  }

  void _handleContentChanged() {
    final deltaJson = encodeQuillDocument(_controller.document);
    widget.onChanged?.call(deltaJson);
    if (_errorText != null) {
      validate();
    }
  }

  /// Programmatically set content (useful when loading syllabus from another model)
  void setContent(String newContent) {
    final doc = parseQuillDocument(newContent);
    setState(() {
      _controller.document = doc;
    });
    widget.onChanged?.call(encodeQuillDocument(doc));
  }

  /// Get current content as Delta JSON string
  String get deltaJson => encodeQuillDocument(_controller.document);

  /// Get plain text without formatting
  String get plainText => _controller.document.toPlainText().trim();

  /// Validate field
  bool validate() {
    if (widget.validator != null) {
      final error = widget.validator!(plainText);
      setState(() {
        _errorText = error;
      });
      return error == null;
    }
    return true;
  }

  @override
  void didUpdateWidget(covariant AppRichTextEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialContent != oldWidget.initialContent &&
        widget.initialContent != null &&
        widget.initialContent != deltaJson) {
      setContent(widget.initialContent!);
    }
  }

  @override
  void dispose() {
    _controller.removeListener(_handleContentChanged);
    _controller.dispose();
    _focusNode.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasError = _errorText != null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (widget.labelText != null) ...[
          Row(
            children: [
              Expanded(
                child: Text(
                  widget.labelText!,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: hasError ? theme.colorScheme.error : Colors.grey.shade800,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 4),
              const Icon(Icons.edit_note, size: 16, color: Color(0xFF0D9488)),
            ],
          ),
          const SizedBox(height: 6),
        ],

        // Container with border & toolbar & editor
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: hasError
                  ? theme.colorScheme.error
                  : (_focusNode.hasFocus ? const Color(0xFF0D9488) : Colors.grey.shade300),
              width: _focusNode.hasFocus ? 1.5 : 1.0,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Toolbar
              Container(
                color: Colors.grey.shade100,
                child: Directionality(
                  textDirection: TextDirection.rtl,
                  child: QuillSimpleToolbar(
                    controller: _controller,
                    config: const QuillSimpleToolbarConfig(
                      showBoldButton: true,
                      showItalicButton: true,
                      showUnderLineButton: true,
                      showStrikeThrough: true,
                      showListBullets: true,
                      showListNumbers: true,
                      showListCheck: false,
                      showCodeBlock: false,
                      showQuote: true,
                      showIndent: true,
                      showLink: false,
                      showUndo: true,
                      showRedo: true,
                      showClearFormat: true,
                      showAlignmentButtons: false,
                      showSearchButton: false,
                      showSubscript: false,
                      showSuperscript: false,
                      showInlineCode: false,
                      showBackgroundColorButton: false,
                      showColorButton: false,
                      showFontFamily: false,
                      showFontSize: false,
                    ),
                  ),
                ),
              ),
              const Divider(height: 1, thickness: 1, color: Color(0xFFE5E7EB)),

              // Editor area
              ConstrainedBox(
                constraints: BoxConstraints(minHeight: widget.minHeight, maxHeight: 280),
                child: Directionality(
                  textDirection: TextDirection.rtl,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    child: QuillEditor(
                      controller: _controller,
                      focusNode: _focusNode,
                      scrollController: _scrollController,
                      config: QuillEditorConfig(
                        placeholder: widget.hintText ?? 'متن سرفصل‌ها را اینجا بنویسید...',
                        padding: EdgeInsets.zero,
                        autoFocus: false,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),

        // Helper or Error text
        if (hasError)
          Padding(
            padding: const EdgeInsets.only(top: 6, right: 12),
            child: Text(
              _errorText!,
              style: TextStyle(color: theme.colorScheme.error, fontSize: 11),
            ),
          )
        else if (widget.helperText != null)
          Padding(
            padding: const EdgeInsets.only(top: 6, right: 12),
            child: Text(
              widget.helperText!,
              style: TextStyle(color: Colors.grey.shade600, fontSize: 11),
            ),
          ),
      ],
    );
  }
}
