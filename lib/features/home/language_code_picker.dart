import 'package:flutter/material.dart';

import 'package:LingoMate/features/home/iso_language_names.dart';
import 'package:LingoMate/features/home/language_labels.dart';

Future<String?> showLanguageCodePicker(
  BuildContext context, {
  required String title,
  String? current,
  String? automaticLabel,
}) {
  final codes = {...isoLanguageNames.keys, ...kLanguageDisplayNames.keys}
      .where((code) => !isCollectionOnlyLanguage(code))
      .toList()
    ..sort((a, b) => languageDisplayName(a).compareTo(languageDisplayName(b)));
  return showDialog<String>(
    context: context,
    builder: (dialog) => SimpleDialog(
      title: Text(title),
      children: [
        if (automaticLabel != null)
          _option(dialog, '', automaticLabel, current == null),
        for (final code in codes)
          _option(dialog, code, languageDisplayName(code),
              languageCodesMatch(current ?? '', code)),
      ],
    ),
  );
}

Widget _option(
        BuildContext context, String code, String label, bool selected) =>
    SimpleDialogOption(
      onPressed: () => Navigator.pop(context, code),
      child: Row(
        children: [
          Expanded(child: Text(label)),
          if (selected) const Icon(Icons.check),
        ],
      ),
    );
