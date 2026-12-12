import 'package:chat_app/screens/auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:chat_app/features/common.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('auth screen shows the login form', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: AuthScreen()));

    expect(find.text('FlutterChat'), findsOneWidget);
    expect(find.byType(TextFormField), findsNWidgets(2));
    expect(find.text('Login'), findsWidgets);
  });
  testWidgets('language picker switches login to Urdu and Hindi', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(
      ValueListenableBuilder<Locale>(
        valueListenable: language,
        builder: (_, locale, __) => MaterialApp(
          locale: locale,
          supportedLocales: const [Locale('en'), Locale('ur'), Locale('hi')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: const AuthScreen(),
        ),
      ),
    );
    for (final choice in [
      ('اردو', 'لاگ ان', TextDirection.rtl),
      ('हिन्दी', 'लॉग इन', TextDirection.ltr),
    ]) {
      await tester.tap(find.byIcon(Icons.language));
      await tester.pumpAndSettle();
      await tester.tap(find.text(choice.$1));
      await tester.pumpAndSettle();
      expect(find.text(choice.$2), findsWidgets);
      expect(
        Directionality.of(tester.element(find.byType(AuthScreen))),
        choice.$3,
      );
    }
    language.value = const Locale('en');
    await tester.pumpAndSettle();
  });
}
