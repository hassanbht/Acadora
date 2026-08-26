import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:acadora_mobile/main.dart';

void main() {
  testWidgets('Acadora app boots up with OtpLoginScreen on initial load', (WidgetTester tester) async {
    await tester.pumpWidget(const ProviderScope(child: AcadoraApp()));
    await tester.pumpAndSettle();

    expect(find.text('سامانه یکپارچه آکادورا'), findsOneWidget);
    expect(find.text('ورود به حساب کاربری با شماره همراه'), findsOneWidget);
  });
}
