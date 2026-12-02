import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:futuremug_interviewer/app.dart';

import 'helpers/test_app.dart';

void main() {
  testWidgets('starts at login, signs in to the dashboard', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: testOverrides(),
        child: const FuturemugPanelApp(),
      ),
    );
    // Splash waits at least 800 ms.
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.text('Welcome back'), findsOneWidget);

    await tester.enterText(
      find.byType(TextFormField).at(0),
      'panel@example.com',
    );
    await tester.enterText(find.byType(TextFormField).at(1), 'secret');
    await tester.tap(find.text('Sign in'));
    await tester.pumpAndSettle();

    expect(find.text('Next interview'), findsOneWidget);
    expect(find.text('New requests'), findsOneWidget);
  });
}
