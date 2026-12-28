import 'package:flutter/material.dart';

import 'package:LingoMate/features/ai_practice/practice_chrome.dart';
import 'package:LingoMate/features/ai_practice/practice_vocabulary.dart';
import 'package:LingoMate/shared/models/vocabulary_item.dart';
import 'package:LingoMate/shared/widgets/gradient_shell.dart';
import 'package:LingoMate/theme/app_theme.dart';

class ChoosePracticeWordsScreen extends StatefulWidget {
  const ChoosePracticeWordsScreen({
    super.key,
    required this.items,
    required this.selected,
    this.collectionSize,
  });

  final List<VocabularyItem> items;
  final Set<String> selected;
  final int? collectionSize;

  @override
  State<ChoosePracticeWordsScreen> createState() =>
      _ChoosePracticeWordsScreenState();
}

class _ChoosePracticeWordsScreenState extends State<ChoosePracticeWordsScreen> {
  late final _selected = Set<String>.of(widget.selected);
  late final _index = [
    for (final chosen in [true, false])
      for (final item in widget.items)
        if (widget.selected.contains(item.id) == chosen)
          (
            item: item,
            text: [
              item.surfaceForm,
              if (item.gloss != null) item.gloss!,
              ...item.translatedMeanings.values,
            ].map(practiceSearchText).join('\n'),
          ),
  ];
  late List<VocabularyItem> _visible = _index.map((row) => row.item).toList();
  bool _showLimit = false;

  void _search(String value) {
    final query = practiceSearchText(value);
    setState(() {
      _visible = [
        for (final row in _index)
          if (row.text.contains(query)) row.item,
      ];
    });
  }

  void _toggle(String id) {
    setState(() {
      _showLimit = false;
      if (_selected.remove(id)) return;
      if (_selected.length >= maxPracticeWords) {
        _showLimit = true;
      } else {
        _selected.add(id);
      }
    });
  }

  void _changeSelection(Set<String> ids) => setState(() {
        _selected
          ..clear()
          ..addAll(ids);
        _showLimit = false;
      });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ink = practiceInk(context);
    final muted = practiceMuted(context);
    final count = _selected.length;
    final total = widget.collectionSize ?? widget.items.length;
    return GradientScaffold(
      appBar: practiceAppBar(context, 'Choose words'),
      body: SafeArea(
        bottom: false,
        child: PracticeWidth(
          child: Column(
            children: [
              Expanded(
                child: CustomScrollView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  slivers: [
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(
                          practicePadding, 12, practicePadding, 8),
                      sliver: SliverList.list(
                        children: [
                          TextField(
                            textInputAction: TextInputAction.search,
                            onChanged: _search,
                            decoration: InputDecoration(
                              labelText: 'Search vocabulary',
                              prefixIcon: const Icon(Icons.search_rounded),
                              contentPadding:
                                  const EdgeInsets.symmetric(vertical: 10),
                              fillColor: PracticeTint.lilac.fill(context),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(16),
                                borderSide: BorderSide.none,
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 10,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            alignment: WrapAlignment.spaceBetween,
                            children: [
                              Semantics(
                                liveRegion: true,
                                child: Text(
                                  '$count of $total selected',
                                  style: theme.textTheme.titleSmall
                                      ?.copyWith(fontWeight: FontWeight.w800),
                                ),
                              ),
                              Wrap(
                                children: [
                                  TextButton(
                                    onPressed: count == 0
                                        ? null
                                        : () => _changeSelection({}),
                                    child: Text('Clear all',
                                        style: TextStyle(
                                            color: count == 0 ? null : ink)),
                                  ),
                                  TextButton(
                                    onPressed: widget.items.isEmpty
                                        ? null
                                        : () => _changeSelection(
                                            fillPracticeWords(widget.items,
                                                now: DateTime.now(),
                                                prioritise: false)),
                                    child: Text('Shuffle',
                                        style: TextStyle(color: ink)),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          if (widget.items.length < total)
                            Text(
                              '${widget.items.length} match the practice language.',
                              style: theme.textTheme.bodySmall
                                  ?.copyWith(color: muted),
                            ),
                          if (widget.items.length > maxPracticeWords)
                            Text(
                              'Choose up to $maxPracticeWords per practice.',
                              style: theme.textTheme.bodySmall
                                  ?.copyWith(color: muted),
                            ),
                          if (_showLimit)
                            Semantics(
                              liveRegion: true,
                              child: Text('Unselect a word to choose another.',
                                  style: TextStyle(color: ink)),
                            ),
                          if (_visible.isEmpty)
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 18),
                              child: Text('No matching words.'),
                            ),
                        ],
                      ),
                    ),
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(
                          practicePadding, 0, practicePadding, 10),
                      sliver: SliverList.builder(
                        itemCount: _visible.length,
                        itemBuilder: (context, index) {
                          final item = _visible[index];
                          final selected = _selected.contains(item.id);
                          final tint = PracticeTint
                              .values[index % PracticeTint.values.length];
                          final border = BorderRadius.vertical(
                            top: index == 0
                                ? const Radius.circular(20)
                                : Radius.zero,
                            bottom: index == _visible.length - 1
                                ? const Radius.circular(20)
                                : Radius.zero,
                          );
                          return Material(
                            key: ValueKey(item.id),
                            color: linguliaColorsOf(context).cardFill,
                            borderRadius: border,
                            clipBehavior: Clip.antiAlias,
                            child: Column(
                              children: [
                                if (index != 0) const PracticeDivider(),
                                Semantics(
                                  selected: selected,
                                  child: ListTile(
                                    shape: const RoundedRectangleBorder(),
                                    visualDensity:
                                        const VisualDensity(vertical: -2),
                                    onTap: () => _toggle(item.id),
                                    contentPadding: const EdgeInsets.symmetric(
                                        horizontal: 14),
                                    leading: PracticeIconTile(
                                        _localIcon(item), tint),
                                    title: Text(
                                      item.surfaceForm,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                          fontWeight: FontWeight.w800),
                                    ),
                                    subtitle: Text(
                                      item.gloss ??
                                          item.translatedMeanings.values
                                              .firstOrNull ??
                                          'No translation saved',
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(color: muted),
                                    ),
                                    trailing: Icon(
                                      selected
                                          ? Icons.check_circle_rounded
                                          : Icons
                                              .radio_button_unchecked_rounded,
                                      color: selected ? ink : muted,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
              PracticeFooter(
                child: PracticeButton(
                  label: 'Use $count ${count == 1 ? 'word' : 'words'}',
                  icon: Icons.auto_awesome,
                  onPressed: count < minPracticeWords
                      ? null
                      : () => Navigator.pop(context, Set<String>.of(_selected)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

IconData _localIcon(VocabularyItem item) {
  final text = item.surfaceForm.trim();
  if (text.endsWith('?') || text.endsWith('؟') || text.endsWith('？')) {
    return Icons.help_outline_rounded;
  }
  if (double.tryParse(text) != null) return Icons.numbers_rounded;
  if (text.contains(' ')) return Icons.chat_bubble_outline_rounded;
  return Icons.text_fields_rounded;
}
