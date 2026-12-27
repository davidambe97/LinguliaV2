import 'dart:async';

import 'package:flutter/material.dart';

import 'package:LingoMate/engines/vocabulary/default_vocabulary_engine.dart';
import 'package:LingoMate/engines/vocabulary/vocabulary_engine.dart';
import 'package:LingoMate/features/home/home_screen.dart';
import 'package:LingoMate/features/home/language_labels.dart';
import 'package:LingoMate/features/phrase_management/phrase_speech.dart';
import 'package:LingoMate/features/phrase_management/phrase_translation.dart';
import 'package:LingoMate/features/phrase_management/save_phrase_dialog.dart';
import 'package:LingoMate/features/shell/home_navigation.dart';
import 'package:LingoMate/shared/models/vocabulary_item.dart';
import 'package:LingoMate/shared/widgets/gradient_shell.dart';
import 'package:LingoMate/shared/widgets/lingulia_chrome.dart';
import 'package:LingoMate/shared/widgets/lingulia_surface.dart';
import 'package:LingoMate/theme/app_theme.dart';

class PhraseManagementScreen extends StatefulWidget {
  static const id = 'PhraseManagementScreen';

  const PhraseManagementScreen({super.key, this.embeddedInShell = false});

  /// When true, Add-tab chrome (shell owns bottom navigation; no back affordance).
  final bool embeddedInShell;

  @override
  State<PhraseManagementScreen> createState() => _PhraseManagementScreenState();
}

class _PhraseLang {
  const _PhraseLang({
    required this.code,
    required this.label,
    required this.flagAsset,
  });

  final String code;
  final String label;
  final String flagAsset;
}

class _PhraseManagementScreenState extends State<PhraseManagementScreen> {
  static const _langs = <_PhraseLang>[
    _PhraseLang(
      code: 'en',
      label: 'English',
      flagAsset: 'assets/image/languageImage/en.png',
    ),
    _PhraseLang(
      code: 'es',
      label: 'Spanish',
      flagAsset: 'assets/image/languageImage/es.jpg',
    ),
    _PhraseLang(
      code: 'de',
      label: 'German',
      flagAsset: 'assets/image/languageImage/de.png',
    ),
    _PhraseLang(
      code: 'fr',
      label: 'French',
      flagAsset: 'assets/image/languageImage/fr.png',
    ),
    _PhraseLang(
      code: 'it',
      label: 'Italian',
      flagAsset: 'assets/image/languageImage/it2.png',
    ),
    _PhraseLang(
      code: 'pt',
      label: 'Portuguese',
      flagAsset: 'assets/image/languageImage/pt.png',
    ),
  ];

  final TextEditingController _inputController = TextEditingController();
  VocabularyEngine? _vocabularyEngine;
  String _translatedText = '';
  String _sourceLanguage = 'en';
  String _targetLanguage = 'es';
  bool _isSubmitting = false;
  bool _isTranslating = false;
  bool _previewFailed = false;
  bool _sourceChosen = false;
  Timer? _debounce;
  int _previewRequest = 0;

  VocabularyEngine get _engine =>
      _vocabularyEngine ??= DefaultVocabularyEngine();

  _PhraseLang get _source => _langs.firstWhere((l) => l.code == _sourceLanguage,
      orElse: () => _langs.first);

  _PhraseLang get _target => _langs.firstWhere((l) => l.code == _targetLanguage,
      orElse: () => _langs[1]);

  @override
  void dispose() {
    _debounce?.cancel();
    _inputController.dispose();
    super.dispose();
  }

  void _onInputChanged(String _) {
    _previewRequest++;
    setState(() {
      _translatedText = '';
      _isTranslating = _inputController.text.trim().isNotEmpty;
      _previewFailed = false;
    });
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), _translateText);
  }

  Future<void> _translateText() async {
    _debounce?.cancel();
    final request = ++_previewRequest;
    final inputText = _inputController.text.trim();
    if (inputText.isEmpty) {
      if (mounted) {
        setState(() {
          _translatedText = '';
          _isTranslating = false;
        });
      }
      return;
    }
    if (_sourceChosen && _sourceLanguage == _targetLanguage) {
      if (mounted) {
        setState(() {
          _translatedText = inputText;
          _isTranslating = false;
        });
      }
      return;
    }

    setState(() {
      _isTranslating = true;
      _translatedText = '';
      _previewFailed = false;
    });
    try {
      final translated = await translatePhrase(
        inputText,
        _targetLanguage,
        sourceLanguage: _sourceChosen ? _sourceLanguage : null,
      );
      if (!mounted || request != _previewRequest) return;
      setState(() {
        _translatedText = translated;
        _isTranslating = false;
      });
    } catch (_) {
      if (!mounted || request != _previewRequest) return;
      setState(() {
        _translatedText = '';
        _isTranslating = false;
        _previewFailed = true;
      });
    }
  }

  void _clearInput() {
    _debounce?.cancel();
    _previewRequest++;
    _inputController.clear();
    setState(() {
      _translatedText = '';
      _isTranslating = false;
      _previewFailed = false;
    });
  }

  void _swapLanguages() {
    final previousSource = _sourceLanguage;
    final previousTarget = _targetLanguage;
    final previousInput = _inputController.text;
    final previousTranslation = _translatedText;
    setState(() {
      _sourceLanguage = previousTarget;
      _targetLanguage = previousSource;
      _sourceChosen = true;
      if (previousTranslation.isNotEmpty &&
          !previousTranslation.startsWith('Error:')) {
        _inputController.text = previousTranslation;
        _translatedText = previousInput;
      }
    });
    if (_inputController.text.trim().isNotEmpty) {
      _translateText();
    }
  }

  void _selectQuickLanguage(String code) {
    if (code == _targetLanguage) return;
    setState(() {
      if (_sourceChosen && code == _sourceLanguage) {
        _sourceLanguage = _targetLanguage;
        _sourceChosen = true;
      }
      _targetLanguage = code;
    });
    if (_inputController.text.trim().isNotEmpty) {
      _translateText();
    }
  }

  Future<void> _pickLanguage({required bool source}) async {
    final current = source ? _sourceLanguage : _targetLanguage;
    final other = source ? _targetLanguage : _sourceLanguage;
    final chosen = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (context) {
        return SafeArea(
          child: ListView(
            shrinkWrap: true,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
                child: Text(
                  source ? 'Source language' : 'Target language',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
              ),
              if (source)
                ListTile(
                  leading: const Icon(Icons.language),
                  title: const Text('Auto-detect'),
                  trailing: !_sourceChosen ? const Icon(Icons.check) : null,
                  onTap: () => Navigator.pop(context, 'auto'),
                ),
              for (final lang in _langs)
                ListTile(
                  leading: ClipOval(
                    child: Image.asset(
                      lang.flagAsset,
                      width: 32,
                      height: 32,
                      fit: BoxFit.cover,
                    ),
                  ),
                  title: Text(lang.label),
                  trailing: lang.code == current && (!source || _sourceChosen)
                      ? Icon(Icons.check,
                          color: Theme.of(context).colorScheme.primary)
                      : null,
                  enabled: lang.code != other || (!source && !_sourceChosen),
                  onTap: lang.code == other && (source || _sourceChosen)
                      ? null
                      : () => Navigator.pop(context, lang.code),
                ),
            ],
          ),
        );
      },
    );
    if (chosen == null || !mounted) return;
    setState(() {
      if (source) {
        _sourceChosen = chosen != 'auto';
        _sourceLanguage = _sourceChosen ? chosen : 'en';
      } else {
        _targetLanguage = chosen;
      }
    });
    if (_inputController.text.trim().isNotEmpty) {
      _translateText();
    }
  }

  void _speakTranslation() {
    final text = _translatedText.trim();
    if (text.isEmpty || text.startsWith('Error:')) return;
    playPhrase(context, text, speechLocaleFor(_targetLanguage));
  }

  Future<void> _savePhrase({bool translation = false}) async {
    final input = _inputController.text.trim();
    final phrase = translation ? _translatedText.trim() : input;
    if (_isSubmitting || phrase.isEmpty) return;
    setState(() => _isSubmitting = true);
    try {
      final collection = await savePhraseToCollection(
        context,
        vocabulary: () => _engine,
        phrase: phrase,
        sourceLanguage: translation
            ? _targetLanguage
            : _sourceChosen
                ? _sourceLanguage
                : null,
        previewMeaning: _translatedText.isEmpty || _isTranslating
            ? null
            : translation
                ? _sourceChosen
                    ? (text: input, language: _sourceLanguage)
                    : null
                : (text: _translatedText, language: _targetLanguage),
        source:
            translation ? VocabularySource.translate : VocabularySource.manual,
      );

      if (!mounted || collection == null) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Phrase added to ${languageDisplayName(collection)}.'),
        ),
      );
      if (_inputController.text.trim() == input) _clearInput();
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = linguliaColorsOf(context);
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: GradientShell(
        child: Column(
          children: [
            _buildHeader(context),
            Expanded(
              child: SafeArea(
                top: false,
                bottom: false,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(
                    LinguliaTokens.spaceLg,
                    LinguliaTokens.spaceMd,
                    LinguliaTokens.spaceLg,
                    LinguliaTokens.spaceXl,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _buildLanguageRow(scheme),
                      const SizedBox(height: LinguliaTokens.spaceMd),
                      _buildInputCard(colors),
                      const SizedBox(height: LinguliaTokens.spaceMd),
                      _buildTranslationCard(scheme, colors),
                      const SizedBox(height: LinguliaTokens.spaceLg),
                      _buildAddButton(),
                      const SizedBox(height: LinguliaTokens.spaceLg),
                      _buildQuickLanguages(scheme, colors),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: linguliaHeaderColor(context),
        borderRadius: linguliaHeaderCorners,
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            4,
            0,
            LinguliaTokens.spaceLg,
            0,
          ),
          child: Row(
            children: [
              if (!widget.embeddedInShell)
                IconButton(
                  tooltip: 'Back',
                  icon: const Icon(Icons.chevron_left_rounded,
                      color: Colors.white),
                  onPressed: () {
                    if (Navigator.of(context).canPop()) {
                      Navigator.of(context).pop();
                    } else {
                      Navigator.pushReplacementNamed(context, HomeScreen.id);
                    }
                  },
                )
              else
                const IconTheme(
                  data: IconThemeData(color: Colors.white),
                  child: LearnHomeButton(),
                ),
              const Expanded(
                child: Text(
                  'Translate and Add Phrase',
                  textAlign: TextAlign.start,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.2,
                  ),
                ),
              ),
              const SizedBox(width: 40),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLanguageRow(ColorScheme scheme) {
    return Row(
      children: [
        Expanded(child: _languageDropdown(lang: _source, isSource: true)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Material(
            color: scheme.primary,
            borderRadius: BorderRadius.circular(14),
            elevation: 2,
            shadowColor: scheme.primary.withValues(alpha: 0.35),
            child: InkWell(
              key: const Key('add_swap_languages'),
              onTap: _swapLanguages,
              borderRadius: BorderRadius.circular(14),
              child: const SizedBox(
                width: 44,
                height: 44,
                child: Icon(Icons.swap_horiz, color: Colors.white),
              ),
            ),
          ),
        ),
        Expanded(child: _languageDropdown(lang: _target, isSource: false)),
      ],
    );
  }

  Widget _languageDropdown({
    required _PhraseLang lang,
    required bool isSource,
  }) {
    final autoDetect = isSource && !_sourceChosen;
    return LinguliaSurface(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      onTap: () => _pickLanguage(source: isSource),
      borderRadius: BorderRadius.circular(16),
      child: Row(
        children: [
          if (autoDetect)
            const SizedBox(width: 28, child: Icon(Icons.language, size: 20))
          else
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: Image.asset(
                lang.flagAsset,
                width: 28,
                height: 20,
                fit: BoxFit.cover,
              ),
            ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              autoDetect ? 'Auto-detect' : lang.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 15,
              ),
            ),
          ),
          Icon(
            Icons.keyboard_arrow_down_rounded,
            color: linguliaColorsOf(context).mutedText,
          ),
        ],
      ),
    );
  }

  Widget _buildInputCard(LinguliaColors colors) {
    return LinguliaSurface(
      padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
      borderRadius: BorderRadius.circular(LinguliaTokens.radiusMd),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: TextField(
              key: const Key('add_phrase_input'),
              controller: _inputController,
              minLines: 2,
              maxLines: 5,
              onChanged: _onInputChanged,
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w500,
                height: 1.35,
              ),
              decoration: InputDecoration(
                hintText: 'Enter text…',
                hintStyle: TextStyle(color: colors.mutedText),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                filled: false,
                isDense: true,
                contentPadding: EdgeInsets.zero,
              ),
            ),
          ),
          if (_inputController.text.isNotEmpty)
            IconButton(
              key: const Key('add_clear_input'),
              tooltip: 'Clear',
              onPressed: _clearInput,
              icon: Icon(
                Icons.cancel,
                color: colors.mutedText.withValues(alpha: 0.85),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildTranslationCard(ColorScheme scheme, LinguliaColors colors) {
    final hasTranslation =
        _translatedText.isNotEmpty && !_translatedText.startsWith('Error:');
    final display = _translatedText.isEmpty
        ? (_isTranslating
            ? 'Translating…'
            : _previewFailed
                ? 'Translation unavailable. You can still save the entered phrase.'
                : 'Translation will appear here')
        : _translatedText;

    return LinguliaSurface(
      padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
      borderRadius: BorderRadius.circular(LinguliaTokens.radiusMd),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              display,
              style: TextStyle(
                fontSize: 17,
                fontWeight: hasTranslation ? FontWeight.w700 : FontWeight.w500,
                height: 1.35,
                color:
                    hasTranslation ? LinguliaTokens.brandInk : colors.mutedText,
              ),
            ),
          ),
          IconButton(
            key: const Key('add_speak_translation'),
            tooltip: 'Speak translation',
            onPressed: hasTranslation ? _speakTranslation : null,
            icon: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: hasTranslation
                    ? scheme.primary
                    : scheme.primary.withValues(alpha: 0.35),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.volume_up_rounded,
                  color: Colors.white, size: 20),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAddButton() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FilledButton.icon(
          key: const Key('add_to_collection_button'),
          onPressed: _isSubmitting || _inputController.text.trim().isEmpty
              ? null
              : _savePhrase,
          icon: const Icon(Icons.add),
          label: const Text('Save entered phrase'),
        ),
        if (_translatedText.isNotEmpty && !_isTranslating)
          TextButton(
            onPressed:
                _isSubmitting ? null : () => _savePhrase(translation: true),
            child: const Text('Save translation instead'),
          ),
      ],
    );
  }

  Widget _buildQuickLanguages(ColorScheme scheme, LinguliaColors colors) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Quick Languages',
          style: TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 15,
            color: colors.mutedText.withValues(alpha: 0.95),
          ),
        ),
        const SizedBox(height: LinguliaTokens.spaceMd),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            for (final lang in _langs)
              _QuickFlagChip(
                lang: lang,
                selected: lang.code == _targetLanguage,
                onTap: () => _selectQuickLanguage(lang.code),
              ),
          ],
        ),
      ],
    );
  }
}

class _QuickFlagChip extends StatelessWidget {
  const _QuickFlagChip({
    required this.lang,
    required this.selected,
    required this.onTap,
  });

  final _PhraseLang lang;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: selected ? scheme.primary : Colors.transparent,
                width: 2.5,
              ),
              boxShadow: selected
                  ? [
                      BoxShadow(
                        color: scheme.primary.withValues(alpha: 0.35),
                        blurRadius: 10,
                        spreadRadius: 1,
                      ),
                    ]
                  : null,
            ),
            child: ClipOval(
              child: Image.asset(
                lang.flagAsset,
                width: 40,
                height: 40,
                fit: BoxFit.cover,
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            lang.code.toUpperCase(),
            style: TextStyle(
              fontSize: 12,
              fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
              color: selected
                  ? scheme.primary
                  : linguliaColorsOf(context).mutedText,
            ),
          ),
        ],
      ),
    );
  }
}
