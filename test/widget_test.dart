import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:LingoMate/features/shell/home_navigation.dart';
import 'package:LingoMate/theme/app_theme.dart';

void main() {
  testWidgets(
      'Lingulia headers preserve theme purple, white chrome and the curve',
      (tester) async {
    final theme = LinguliaThemes.cosmicLight;
    await tester.pumpWidget(MaterialApp(
      theme: theme,
      home: Scaffold(
        appBar: AppBar(
          title: const Text('Games Hub'),
          leading: const LearnHomeButton(),
          actions: [
            IconButton(onPressed: () {}, icon: const Icon(Icons.refresh)),
          ],
        ),
      ),
    ));
    expect(find.text('Games Hub'), findsOneWidget);
    expect(find.byIcon(Icons.chevron_left_rounded), findsOneWidget);
    expect(find.byIcon(Icons.refresh), findsOneWidget);
    expect(theme.appBarTheme.backgroundColor, theme.colorScheme.primary);
    expect(theme.scaffoldBackgroundColor, Colors.transparent);
    expect(theme.appBarTheme.titleTextStyle!.color, Colors.white);
    expect(
      (theme.appBarTheme.shape! as RoundedRectangleBorder).borderRadius,
      linguliaHeaderCorners,
    );
  });
}
