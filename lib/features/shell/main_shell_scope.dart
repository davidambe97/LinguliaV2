import 'package:flutter/material.dart';

import 'package:LingoMate/features/shell/shell_feature.dart';

/// Lets shell tab / feature pages switch Add · Home · Menu without leaving
/// [MainShell], and open in-shell features that keep the persistent navbar.
class MainShellScope extends InheritedWidget {
  const MainShellScope({
    super.key,
    required this.currentIndex,
    required this.selectTab,
    required this.openFeature,
    required this.clearFeature,
    this.onOpenDictionaryCollection,
    this.activeFeature,
    required super.child,
  });

  /// 0 Add · 1 Home · 2 Menu
  final int currentIndex;
  final ValueChanged<int> selectTab;
  final ValueChanged<ShellFeature> openFeature;
  final VoidCallback clearFeature;
  final ValueChanged<String>? onOpenDictionaryCollection;
  final ShellFeature? activeFeature;

  void openDictionaryCollection(String code) {
    final openCollection = onOpenDictionaryCollection;
    if (openCollection == null) {
      openFeature(ShellFeature.dictionary);
    } else {
      openCollection(code);
    }
  }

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
        activeFeature != oldWidget.activeFeature ||
        selectTab != oldWidget.selectTab ||
        openFeature != oldWidget.openFeature ||
        onOpenDictionaryCollection != oldWidget.onOpenDictionaryCollection ||
        clearFeature != oldWidget.clearFeature;
  }
}
