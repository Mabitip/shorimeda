import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shiromeda/core/theme/shiromeda_palette.dart';
import 'package:shiromeda/features/profile/info_pages_screen.dart';

void main() {
  testWidgets('InfoPageScreen renders full Privacy Policy in Light mode', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(extensions: const [ShiromedaPalette.light]),
        home: const InfoPageScreen(pageKey: 'privacy'),
      ),
    );
    await tester.pump();

    expect(find.text('Privacy Policy'), findsWidgets);
    expect(find.text('1. Overview & Data Controller'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('11. Changes & Privacy Contact'),
      350,
    );
    expect(find.text('11. Changes & Privacy Contact'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Read Terms & Conditions'),
      350,
    );
    expect(find.text('Read Terms & Conditions'), findsOneWidget);
  });

  testWidgets('InfoPageScreen renders full Terms & Conditions in Dark mode', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark().copyWith(
          extensions: const [ShiromedaPalette.dark],
        ),
        home: const InfoPageScreen(pageKey: 'terms'),
      ),
    );
    await tester.pump();

    expect(find.text('Terms & Conditions'), findsWidgets);
    expect(find.text('1. Acceptance of Terms'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('5. Shiromeda Wallet, Top-Ups & OCR Verification'),
      350,
    );
    expect(
      find.text('5. Shiromeda Wallet, Top-Ups & OCR Verification'),
      findsOneWidget,
    );
    await tester.scrollUntilVisible(
      find.text('12. Governing Law & Contact'),
      350,
    );
    expect(find.text('12. Governing Law & Contact'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Read Privacy Policy'), 350);
    expect(find.text('Read Privacy Policy'), findsOneWidget);
  });
}
