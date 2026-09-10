import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'rich_text_editor.dart';

/// A read-only viewer for rich text formatted with Flutter Quill (Delta JSON or plain text)
class AppRichTextViewer extends StatefulWidget {
  final String? content;
  final TextStyle? defaultTextStyle;
  final EdgeInsetsGeometry padding;
  final String? emptyPlaceholder;

  const AppRichTextViewer({
    super.key,
    required this.content,
    this.defaultTextStyle,
    this.padding = EdgeInsets.zero,
    this.emptyPlaceholder,
  });

  @override
  State<AppRichTextViewer> createState() => _AppRichTextViewerState();
}

class _AppRichTextViewerState extends State<AppRichTextViewer> {
  late QuillController _controller;
  final FocusNode _focusNode = FocusNode(canRequestFocus: false);
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _initController();
  }

  void _initController() {
    final doc = parseQuillDocument(widget.content);
    _controller = QuillController(
      document: doc,
      selection: const TextSelection.collapsed(offset: 0),
      readOnly: true,
    );
  }

  @override
  void didUpdateWidget(covariant AppRichTextViewer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.content != oldWidget.content) {
      final doc = parseQuillDocument(widget.content);
      setState(() {
        _controller.document = doc;
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.content == null || widget.content!.trim().isEmpty) {
      if (widget.emptyPlaceholder != null) {
        return Text(
          widget.emptyPlaceholder!,
          style: TextStyle(fontSize: 12, color: Colors.grey.shade500),
        );
      }
      return const SizedBox.shrink();
    }

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Padding(
        padding: widget.padding,
        child: QuillEditor(
          controller: _controller,
          focusNode: _focusNode,
          scrollController: _scrollController,
          config: const QuillEditorConfig(
            scrollable: false,
            padding: EdgeInsets.zero,
            showCursor: false,
            enableInteractiveSelection: true,
            autoFocus: false,
          ),
        ),
      ),
    );
  }
}
