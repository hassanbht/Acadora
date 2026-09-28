import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:acadora_mobile/main.dart';

void main() {
  testWidgets('Acadora app boots up with OtpLoginScreen on initial load',
      (WidgetTester tester) async {
    await tester.pumpWidget(const ProviderScope(child: AcadoraApp()));
    await tester.pumpAndSettle();

    expect(find.text('سامانه یکپارچه'), findsOneWidget);
    expect(find.text('موبایل یا کد ملی (نام کاربری)'), findsOneWidget);
    expect(find.text('Password (کلمه عبور)'), findsOneWidget);
    expect(find.text('ورود به سامانه'), findsOneWidget);
  });
}
