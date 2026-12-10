import 'dart:async';
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import 'package:LingoMate/engines/vocabulary/default_vocabulary_engine.dart';
import 'package:LingoMate/engines/vocabulary/vocabulary_engine.dart';
import 'package:LingoMate/features/home/home_screen.dart';
import 'package:LingoMate/features/phrase_management/phrase_speech.dart';
import 'package:LingoMate/shared/models/collection.dart';
import 'package:LingoMate/shared/models/vocabulary_item.dart';
import 'package:LingoMate/shared/widgets/gradient_shell.dart';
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
  String _saveCollectionCode = 'General';
  List<VocabCollection> _collections = [VocabCollection.general()];
  bool _isSubmitting = false;
  bool _isTranslating = false;
  Timer? _debounce;
  // Existing Translate API key (preserve engine path).
  final apiKey = 'AIzaSyCjL69fqRRLfHcLcWxUy9jzINKeMrGOJI0';

  VocabularyEngine get _engine =>
      _vocabularyEngine ??= DefaultVocabularyEngine();

  _PhraseLang get _source =>
      _langs.firstWhere((l) => l.code == _sourceLanguage, orElse: () => _langs.first);

  _PhraseLang get _target =>
      _langs.firstWhere((l) => l.code == _targetLanguage, orElse: () => _langs[1]);

  @override
  void initState() {
    super.initState();
    _loadCollections();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _inputController.dispose();
    super.dispose();
  }

  bool get _signedIn {
    try {
      return FirebaseAuth.instance.currentUser != null;
    } catch (_) {
      return false;
    }
  }

  Future<void> _loadCollections() async {
    try {
      if (!_signedIn) {
        if (mounted) {
          setState(() => _collections = [VocabCollection.general()]);
        }
        return;
      }
      final list = await _engine.listCollections();
      if (!mounted) return;
      setState(() {
        _collections = list.isEmpty ? [VocabCollection.general()] : list;
        if (!_collections.any(
          (c) => (c.languageCode ?? c.name) == _saveCollectionCode,
        )) {
          _saveCollectionCode =
              _collections.first.languageCode ?? _collections.first.name;
        }
      });
    } catch (_) {
      if (mounted) {
        setState(() => _collections = [VocabCollection.general()]);
      }
    }
  }

  Future<String> translate(
    String text,
    String targetLanguage, {
    String? sourceLanguage,
  }) async {
    final url =
        'https://translation.googleapis.com/language/translate/v2?key=$apiKey';
    final body = <String, dynamic>{
      'q': text,
      'target': targetLanguage,
      'format': 'text',
    };
    if (sourceLanguage != null && sourceLanguage.isNotEmpty) {
      body['source'] = sourceLanguage;
    }
    final response = await http.post(
      Uri.parse(url),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(body),
    );

    if (response.statusCode == 200) {
      final jsonResponse = jsonDecode(response.body);
      return jsonResponse['data']['translations'][0]['translatedText'] as String;
    }
    // Keep UI compact — never dump raw API JSON into the translation card.
    throw Exception('Translation unavailable (${response.statusCode}).');
  }

  void _onInputChanged(String _) {
    setState(() {});
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), _translateText);
  }

  Future<void> _translateText() async {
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
    if (_sourceLanguage == _targetLanguage) {
      if (mounted) {
        setState(() {
          _translatedText = inputText;
          _isTranslating = false;
        });
      }
      return;
    }

    setState(() => _isTranslating = true);
    try {
      final translated = await translate(
        inputText,
        _targetLanguage,
        sourceLanguage: _sourceLanguage,
      );
      if (!mounted) return;
      setState(() {
        _translatedText = translated;
        _isTranslating = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _translatedText = '';
        _isTranslating = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not translate. Check your connection and try again.'),
        ),
      );
    }
  }

  void _clearInput() {
    _inputController.clear();
    setState(() => _translatedText = '');
  }

  void _swapLanguages() {
    final previousSource = _sourceLanguage;
    final previousTarget = _targetLanguage;
    final previousInput = _inputController.text;
    final previousTranslation = _translatedText;
    setState(() {
      _sourceLanguage = previousTarget;
      _targetLanguage = previousSource;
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
      if (code == _sourceLanguage) {
        _sourceLanguage = _targetLanguage;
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
                  trailing: lang.code == current
                      ? Icon(Icons.check, color: Theme.of(context).colorScheme.primary)
                      : null,
                  enabled: lang.code != other,
                  onTap: lang.code == other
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
        _sourceLanguage = chosen;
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
    speakPhrase(text, _targetLanguage);
    if (!kIsWeb && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Speech playback is available on web.')),
      );
    }
  }

  Future<void> _addPhraseToFirebase() async {
    final translatedText = _translatedText.trim();

    if (_isSubmitting) return;

    if (translatedText.isEmpty || translatedText.startsWith('Error:')) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No translation to add.')),
      );
      return;
    }

    setState(() => _isSubmitting = true);
    try {
      if (!_signedIn) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Please sign in to add phrases.')),
          );
        }
        return;
      }

      await _engine.addManual(
        surfaceForm: translatedText,
        languageCode: _saveCollectionCode,
        gloss: _inputController.text.trim().isEmpty
            ? null
            : _inputController.text.trim(),
        source: VocabularySource.translate,
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Phrase added to $_saveCollectionCode.'),
        ),
      );

      setState(() {
        _inputController.clear();
        _translatedText = '';
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error adding phrase: $e')),
        );
      }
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
                      // David: Quick Languages ABOVE Save to Collection.
                      _buildQuickLanguages(scheme, colors),
                      const SizedBox(height: LinguliaTokens.spaceLg),
                      _buildSaveToCollection(scheme, colors),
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
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: LinguliaTokens.brandGradient,
        boxShadow: [
          BoxShadow(
            color: LinguliaTokens.brandPrimary.withValues(alpha: 0.28),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            widget.embeddedInShell ? LinguliaTokens.spaceLg : 8,
            LinguliaTokens.spaceSm,
            LinguliaTokens.spaceLg,
            LinguliaTokens.spaceMd,
          ),
          child: Row(
            children: [
              if (!widget.embeddedInShell)
                IconButton(
                  icon: const Icon(Icons.arrow_back, color: Colors.white),
                  onPressed: () {
                    if (Navigator.of(context).canPop()) {
                      Navigator.of(context).pop();
                    } else {
                      Navigator.pushReplacementNamed(context, HomeScreen.id);
                    }
                  },
                )
              else
                const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Translate and Add Phrase',
                  textAlign: TextAlign.center,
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
    return LinguliaSurface(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      onTap: () => _pickLanguage(source: isSource),
      borderRadius: BorderRadius.circular(16),
      child: Row(
        children: [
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
              lang.label,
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
        ? (_isTranslating ? 'Translating…' : 'Translation will appear here')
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
                color: hasTranslation
                    ? LinguliaTokens.brandInk
                    : colors.mutedText,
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
              child: const Icon(Icons.volume_up_rounded, color: Colors.white, size: 20),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAddButton() {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinguliaTokens.brandGradient,
        borderRadius: BorderRadius.circular(LinguliaTokens.radiusPill),
        boxShadow: [
          BoxShadow(
            color: LinguliaTokens.brandPrimary.withValues(alpha: 0.35),
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: const Key('add_to_collection_button'),
          onTap: _isSubmitting ? null : _addPhraseToFirebase,
          borderRadius: BorderRadius.circular(LinguliaTokens.radiusPill),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (_isSubmitting)
                  const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.4,
                      color: Colors.white,
                    ),
                  )
                else ...[
                  const Icon(Icons.add, color: Colors.white),
                  const SizedBox(width: 8),
                  const Text(
                    'Add to Collection',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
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

  Widget _buildSaveToCollection(ColorScheme scheme, LinguliaColors colors) {
    final selected = _collections.firstWhere(
      (c) => (c.languageCode ?? c.name) == _saveCollectionCode,
      orElse: () => _collections.first,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Save to Collection',
          style: TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 15,
            color: colors.mutedText.withValues(alpha: 0.95),
          ),
        ),
        const SizedBox(height: LinguliaTokens.spaceSm),
        LinguliaSurface(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          borderRadius: BorderRadius.circular(16),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              key: const Key('save_to_collection_dropdown'),
              isExpanded: true,
              value: selected.languageCode ?? selected.name,
              icon: Icon(
                Icons.keyboard_arrow_down_rounded,
                color: colors.mutedText,
              ),
              items: [
                for (final c in _collections)
                  DropdownMenuItem(
                    value: c.languageCode ?? c.name,
                    child: Row(
                      children: [
                        Icon(
                          Icons.layers_outlined,
                          size: 22,
                          color: scheme.primary,
                        ),
                        const SizedBox(width: 10),
                        Text(
                          c.name,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
              ],
              onChanged: (value) {
                if (value == null) return;
                setState(() => _saveCollectionCode = value);
              },
            ),
          ),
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

/// Minimal web speech helper — no-op when dart:html is unavailable.