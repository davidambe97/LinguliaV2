import 'dart:convert';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;
import 'package:flutter/material.dart';
import 'package:LingoMate/engines/vocabulary/default_vocabulary_engine.dart';
import 'package:LingoMate/engines/vocabulary/vocabulary_engine.dart';
import 'package:LingoMate/features/home/home_screen.dart';
import 'package:LingoMate/shared/models/vocabulary_item.dart';

class PhraseManagementScreen extends StatefulWidget {
  static const id = 'PhraseManagementScreen';

  const PhraseManagementScreen({super.key, this.embeddedInShell = false});

  /// When true, Add-tab chrome (shell owns bottom navigation; no back affordance).
  final bool embeddedInShell;

  @override
  State<PhraseManagementScreen> createState() => _PhraseManagementScreenState();
}

class _PhraseManagementScreenState extends State<PhraseManagementScreen> {
  final TextEditingController _inputController = TextEditingController();
  final TextEditingController _phraseController = TextEditingController();
  VocabularyEngine? _vocabularyEngine;
  String _translatedText = '';
  String _selectedLanguage = "en"; // Default language
  bool _isSubmitting = false;
  final apiKey = "AIzaSyCjL69fqRRLfHcLcWxUy9jzINKeMrGOJI0"; // Access API key securely

  VocabularyEngine get _engine =>
      _vocabularyEngine ??= DefaultVocabularyEngine();

  @override
  void dispose() {
    _inputController.dispose();
    _phraseController.dispose();
    super.dispose();
  }

  // Function to translate text using Google Translate API
  Future<String> translate(String text, String targetLanguage) async {
    final url = 'https://translation.googleapis.com/language/translate/v2?key=$apiKey';
    final response = await http.post(
      Uri.parse(url),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'q': text,
        'target': targetLanguage,
        'format': 'text'
      }),
    );

    if (response.statusCode == 200) {
      final jsonResponse = jsonDecode(response.body);
      return jsonResponse['data']['translations'][0]['translatedText'];
    } else {
      throw Exception('Failed to translate text: ${response.body}');
    }
  }

  // Function to handle text translation
  void _translateText() async {
    String inputText = _inputController.text;
    if (inputText.isNotEmpty) {
      try {
        String translatedText = await translate(inputText, _selectedLanguage);
        setState(() {
          _translatedText = translatedText;
        });
      } catch (e) {
        setState(() {
          _translatedText = 'Error: $e';
        });
      }
    } else {
      setState(() {
        _translatedText = '';
      });
    }
  }

  // Function to add the translated phrase to Firebase
/*
  void _addToFirebase() async {
    if (_translatedText.isNotEmpty) {
      try {
        // Add phrase to Firebase
        final userId = "userID"; // Fetch or set the current user's ID
        await FirebaseFirestore.instance
            .collection('users')
            .doc(userId)
            .collection('phrases')
            .add({
          'content': _inputController.text, // Original phrase
          'translation': _translatedText,   // Translated phrase
          'timestamp': FieldValue.serverTimestamp(),
        });

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Phrase added successfully!')),
        );

        // Clear input after adding
        setState(() {
          _inputController.clear();
          _translatedText = '';
        });
      } catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error adding phrase: $e')),
        );
      }
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No translation available to add.')),
      );
    }
  }
*/


  void _addPhraseToFirebase() async {
    // Preserve existing Translate & Add semantics: store the translated text
    // as the phrase in the General list (via Vocabulary Engine → legacy paths).
    final translatedText = _translatedText.trim();

    if (_isSubmitting) return;

    if (translatedText.isNotEmpty) {
      setState(() => _isSubmitting = true);
      try {
        if (FirebaseAuth.instance.currentUser == null) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Please sign in to add phrases.')),
            );
          }
          return;
        }

        await _engine.addManual(
          surfaceForm: translatedText,
          languageCode: 'General',
          source: VocabularySource.translate,
        );

        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Phrase added successfully!')),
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
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No translation to add.')),
      );
    }
  }


  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        automaticallyImplyLeading: !widget.embeddedInShell,
        title: const Text('Translate and Add Phrase'),
        leading: widget.embeddedInShell
            ? null
            : IconButton(
                icon: const Icon(Icons.arrow_back),
                onPressed: () {
                  if (Navigator.of(context).canPop()) {
                    Navigator.of(context).pop();
                  } else {
                    Navigator.pushReplacementNamed(context, HomeScreen.id);
                  }
                },
              ),
      ),
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Text(
                  'Have a Phrase but don\'t know the translation?',
                  style: TextStyle(fontSize: 16, color: scheme.onSurface),
                  textAlign: TextAlign.center,
                ),
              ),
              Center(
                child: Text(
                  'Text to translate below & add to your list!',
                  style: TextStyle(fontSize: 15, color: scheme.onSurface),
                  textAlign: TextAlign.center,
                ),
              ),
              const SizedBox(height: 30),
              _buildTranslateWidget(),
              const SizedBox(height: 45),
              _buildLanguageSelectionWidget(),
            ],
          ),
        ),
      ),
    );
  }

  // Widget for the translation input and result
  Widget _buildTranslateWidget() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.grey[200],
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.5),
            spreadRadius: 2,
            blurRadius: 5,
            offset: Offset(0, 3),
          ),
        ],
      ),
      padding: EdgeInsets.all(16),
      width: 350,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
            ),
            child: TextField(
              controller: _inputController,
              decoration: InputDecoration(
                hintText: 'Enter text...',
                border: InputBorder.none,
              ),
              onChanged: (value) => _translateText(), // Translate on input change
            ),
          ),
          SizedBox(height: 12),
          Container(
            padding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.blue,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              _translatedText.isEmpty ? 'Translation will appear here' : _translatedText,
              style: TextStyle(color: Colors.white),
            ),
          ),
          SizedBox(height: 12),
          ElevatedButton(
            onPressed: _isSubmitting ? null : _addPhraseToFirebase,
            child: Text(_isSubmitting ? 'Adding…' : 'Add'),
            style: ElevatedButton.styleFrom(
              padding: EdgeInsets.symmetric(vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Widget for the language selection
  Widget _buildLanguageSelectionWidget() {
    return Card(
      shadowColor: Colors.indigoAccent,
      elevation: 4.0,
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: GridView.count(
          crossAxisCount: 3,
          shrinkWrap: true,
          physics: NeverScrollableScrollPhysics(),
          children: [
            _buildCountryIcon('assets/image/languageImage/en.png', 'en'),
            _buildCountryIcon('assets/image/languageImage/square.png', 'es'),
            _buildCountryIcon('assets/image/languageImage/de.png', 'de'),
            _buildCountryIcon('assets/image/languageImage/fr.png', 'fr'),
            _buildCountryIcon('assets/image/languageImage/it2.png', 'it'),
            _buildCountryIcon('assets/image/languageImage/pt.png', 'pt'),
          ],
        ),
      ),
    );
  }

  Widget _buildCountryIcon(String assetPath, String languageCode) {
    final isSelected = languageCode == _selectedLanguage;
    return GestureDetector(
      onTap: () {
        setState(() {
          _selectedLanguage = languageCode;
        });
      },
      child: Opacity(
        opacity: isSelected ? 1.0 : 0.5,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Image.asset(assetPath, width: 50.0, height: 50.0),
            SizedBox(height: 8.0),
            Text(languageCode.toUpperCase()),
          ],
        ),
      ),
    );
  }
}

