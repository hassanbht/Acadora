import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:acadora_mobile/main.dart';

void main() {
  testWidgets('Acadora app boots up with ShellRouter', (WidgetTester tester) async {
    await tester.pumpWidget(const ProviderScope(child: AcadoraApp()));
    await tester.pumpAndSettle();

    expect(find.text('میز کار استاد — آکادورا'), findsOneWidget);
  });
}
