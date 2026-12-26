import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Solid brand header color used for the Lingulia title bar and status area.
///
/// Uses the active theme primary so Cosmic and Aurora stay on the existing
/// purple family. Foreground is white for readable text and icons.
Color linguliaHeaderColor(BuildContext context) {
  return Theme.of(context).colorScheme.primary;
}

Color get linguliaHeaderForeground => Colors.white;

SystemUiOverlayStyle linguliaHeaderOverlayStyle(Color headerColor) {
  return SystemUiOverlayStyle(
    statusBarColor: headerColor,
    statusBarIconBrightness: Brightness.light,
    statusBarBrightness: Brightness.dark,
    systemNavigationBarIconBrightness: Brightness.dark,
  );
}

/// Paints the top safe area in the Lingulia header color and keeps status
/// icons light so they stay readable on Cosmic and Aurora.
class LinguliaStatusChrome extends StatelessWidget {
  const LinguliaStatusChrome({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final headerColor = linguliaHeaderColor(context);
    final padding = MediaQuery.paddingOf(context);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: linguliaHeaderOverlayStyle(headerColor),
      child: ColoredBox(
        color: headerColor,
        child: Column(
          children: [
            SizedBox(
              key: const Key('status_safe_area'),
              height: padding.top,
              width: double.infinity,
            ),
            Expanded(
              child: MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  padding: padding.copyWith(top: 0),
                ),
                child: LinguliaDismissFocus(child: child),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Clears text-field focus when the user taps outside the focused field.
class LinguliaDismissFocus extends StatelessWidget {
  const LinguliaDismissFocus({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        final focus = FocusManager.instance.primaryFocus;
        if (focus != null && focus.hasFocus) {
          focus.unfocus();
        }
      },
      child: child,
    );
  }
}
