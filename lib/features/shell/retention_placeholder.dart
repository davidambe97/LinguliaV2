import 'package:flutter/material.dart';

import 'package:LingoMate/features/retention/retention_home.dart';

/// Remember tab entry — Progress + Retention Engine (Phase 6).
///
/// Kept as [RetentionPlaceholder] so Phase 3–5 call sites keep compiling.
/// Does not replace Home / Learn phrase list.
class RetentionPlaceholder extends StatelessWidget {
  const RetentionPlaceholder({super.key});

  @override
  Widget build(BuildContext context) => const RetentionHome();
}
