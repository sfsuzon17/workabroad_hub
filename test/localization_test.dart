import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:workabroad_hub/core/app_strings.dart';
import 'package:workabroad_hub/widgets/auth_layout.dart';

Future<BuildContext> _pump(WidgetTester tester, Locale locale) async {
  late BuildContext captured;
  await tester.pumpWidget(MaterialApp(
    locale: locale,
    supportedLocales: AppStrings.supportedLocales,
    localizationsDelegates: const [
      AppStrings.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    home: Builder(builder: (context) {
      captured = context;
      return const SizedBox();
    }),
  ));
  return captured;
}

void main() {
  testWidgets('English is returned unchanged with placeholders filled', (tester) async {
    final context = await _pump(tester, const Locale('en'));
    expect(context.tr('Find Jobs'), 'Find Jobs');
    expect(context.tr('{n} jobs found', {'n': 3}), '3 jobs found');
  });

  testWidgets('Korean translations are used when Korean is selected', (tester) async {
    final context = await _pump(tester, const Locale('ko'));
    expect(context.tr('Find Jobs'), isNot('Find Jobs'));
    expect(context.tr('{n} jobs found', {'n': 3}), contains('3'));
  });

  testWidgets('validators return translated messages', (tester) async {
    final context = await _pump(tester, const Locale('en'));
    expect(Validators.email(context, ''), 'This field is required.');
    expect(Validators.email(context, 'not-an-email'), 'Please enter a valid email address.');
    expect(Validators.email(context, 'student@example.com'), isNull);
    expect(Validators.password(context, '123'), 'Password must be at least 6 characters.');
    expect(Validators.phone(context, '010-1234-5678'), isNull);
  });
}
