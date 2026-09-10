import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:acadora_mobile/core/widgets/rich_text_editor.dart';
import 'package:acadora_mobile/core/widgets/rich_text_viewer.dart';

void main() {
  group('Rich Text Delta & Document Utilities Tests', () {
    test('parseQuillDocument handles null and empty text gracefully', () {
      final docNull = parseQuillDocument(null);
      expect(docNull.toPlainText().trim(), isEmpty);

      final docEmpty = parseQuillDocument('   ');
      expect(docEmpty.toPlainText().trim(), isEmpty);
    });

    test('parseQuillDocument handles legacy plain text (backward compatibility)', () {
      const plain = 'سرفصل آموزشی: مبانی طراحی و نقاشی دیجیتال';
      final doc = parseQuillDocument(plain);
      expect(doc.toPlainText().trim(), plain);
    });

    test('parseQuillDocument handles valid Delta JSON and preserves bold formatting', () {
      final deltaOps = [
        {'insert': 'مبانی '},
        {
          'insert': 'طراحی کاراکتر',
          'attributes': {'bold': true}
        },
        {'insert': ' و انیمیشن دوبعدی\n'}
      ];
      final jsonString = jsonEncode(deltaOps);

      final doc = parseQuillDocument(jsonString);
      expect(doc.toPlainText().trim(), 'مبانی طراحی کاراکتر و انیمیشن دوبعدی');

      final reEncoded = encodeQuillDocument(doc);
      expect(reEncoded.contains('"bold":true'), isTrue);
      expect(reEncoded.contains('طراحی کاراکتر'), isTrue);
    });

    test('isQuillContentEmpty detects empty vs non-empty documents', () {
      expect(isQuillContentEmpty(null), isTrue);
      expect(isQuillContentEmpty(''), isTrue);
      expect(isQuillContentEmpty('   '), isTrue);
      expect(isQuillContentEmpty('[{"insert":"\\n"}]'), isTrue);
      expect(isQuillContentEmpty('محتوا دارد'), isFalse);
      expect(
          isQuillContentEmpty(
              '[{"insert":"سرفصل","attributes":{"bold":true}},{"insert":"\\n"}]'),
          isFalse);
    });
  });

  group('Rich Text Widgets UI Tests', () {
    testWidgets('AppRichTextViewer renders legacy plain text and Delta JSON',
        (tester) async {
      const plainContent = 'متن ساده سرفصل';
      final deltaContent = jsonEncode([
        {'insert': 'سرفصل '},
        {
          'insert': 'پیشرفته',
          'attributes': {'bold': true}
        },
        {'insert': '\n'}
      ]);

      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: FlutterQuillLocalizations.localizationsDelegates,
          home: Scaffold(
            body: SingleChildScrollView(
              child: Column(
                children: [
                  const AppRichTextViewer(content: plainContent),
                  AppRichTextViewer(content: deltaContent),
                ],
              ),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.byType(AppRichTextViewer), findsNWidgets(2));
      expect(find.byType(QuillEditor), findsNWidgets(2));
    });

    testWidgets('AppRichTextEditor renders toolbar and accepts initial content',
        (tester) async {
      String? updatedContent;
      final editorKey = GlobalKey<AppRichTextEditorState>();

      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: FlutterQuillLocalizations.localizationsDelegates,
          home: Scaffold(
            body: SingleChildScrollView(
              child: AppRichTextEditor(
                key: editorKey,
                initialContent: 'سرفصل مقدماتی طراحی',
                labelText: 'سرفصل‌های دوره',
                onChanged: (val) {
                  updatedContent = val;
                },
              ),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('سرفصل‌های دوره'), findsOneWidget);
      expect(find.byType(AppRichTextEditor), findsOneWidget);
      expect(find.byType(QuillEditor), findsOneWidget);
      expect(editorKey.currentState?.plainText, 'سرفصل مقدماتی طراحی');
      expect(editorKey.currentState?.deltaJson.contains('سرفصل مقدماتی طراحی'), isTrue);
    });
  });
}
