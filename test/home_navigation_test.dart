import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:LingoMate/features/shell/home_navigation.dart';
import 'package:LingoMate/features/shell/main_shell_scope.dart';
import 'package:LingoMate/features/shell/shell_feature.dart';

void main() {
  testWidgets('LearnHomeButton switches MainShellScope to Home tab',
      (tester) async {
    var selected = 0;
    ShellFeature? feature = ShellFeature.gamesHub;

    await tester.pumpWidget(
      MaterialApp(
        home: MainShellScope(
          currentIndex: selected,
          selectTab: (i) => selected = i,
          openFeature: (f) => feature = f,
          clearFeature: () => feature = null,
          activeFeature: feature,
          child: Scaffold(
            appBar: AppBar(
              leading: const LearnHomeButton(),
              title: const Text('Games Hub'),
            ),
            body: const Text('play'),
          ),
        ),
      ),
    );

    await tester.tap(find.byKey(const Key('learn_home_button')));
    await tester.pump();

    expect(selected, kLearnHomeTabIndex);
    expect(feature, isNull);
  });

  testWidgets('BackOrLearnHomeLeading pops when possible', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            return Scaffold(
              body: TextButton(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => Scaffold(
                        appBar: AppBar(
                          automaticallyImplyLeading: false,
                          leading: const BackOrLearnHomeLeading(),
                          title: const Text('Child'),
                        ),
                        body: const Text('child'),
                      ),
                    ),
                  );
                },
                child: const Text('open'),
              ),
            );
          },
        ),
      ),
    );

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('Child'), findsOneWidget);

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.text('open'), findsOneWidget);
  });

  testWidgets('BackOrLearnHomeLeading shows Home on root route',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          appBar: AppBar(
            automaticallyImplyLeading: false,
            leading: const BackOrLearnHomeLeading(),
            title: const Text('Root'),
          ),
          body: const Text('root'),
        ),
      ),
    );

    expect(find.byKey(const Key('learn_home_button')), findsOneWidget);
  });
}
