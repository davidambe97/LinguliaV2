import 'package:flutter/material.dart';

/// Lets shell tab pages switch Learn · Play · Remember without leaving [MainShell].
class MainShellScope extends InheritedWidget {
  const MainShellScope({
    super.key,
    required this.currentIndex,
    required this.selectTab,
    required super.child,
  });

  final int currentIndex;
  final ValueChanged<int> selectTab;

  static MainShellScope? maybeOf(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<MainShellScope>();
  }

  static MainShellScope of(BuildContext context) {
    final scope = maybeOf(context);
    assert(scope != null, 'MainShellScope not found');
    return scope!;
  }

  @override
  bool updateShouldNotify(MainShellScope oldWidget) {
    return currentIndex != oldWidget.currentIndex ||
        selectTab != oldWidget.selectTab;
  }
}
