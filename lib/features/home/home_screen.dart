import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:water_drop_nav_bar/water_drop_nav_bar.dart';
import 'package:LingoMate/shared/widgets/random_phrase.dart';
import 'package:LingoMate/features/services/home_notification.dart';
import 'package:LingoMate/features/settings/app_settings.dart';
import 'package:LingoMate/features/phrase_management/phrase_management_screen.dart';
import 'package:LingoMate/features/phrase_management/translation_screen.dart';
import 'package:LingoMate/shared/repositories/adapters/legacy_phrase_vocabulary_repository.dart';

class HomeScreen extends StatefulWidget {
  static const String id = 'Home';

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final TextEditingController _phraseController = TextEditingController();
  final TextEditingController _languageController = TextEditingController();
  final LegacyPhraseVocabularyRepository _vocabularyRepository =
      LegacyPhraseVocabularyRepository();
  late CollectionReference _phrasesCollection;
  String _currentTitle = "Memento Meminisse";
  Timer? _timer;
  bool _isFirstTitle = true;
  late BannerAd _bannerAd;
  bool _isBannerAdReady = false;
  late InterstitialAd _interstitialAd;
  bool _isInterstitialAdReady = false;

  // Language list management
  List<String> _languageList = ['General']; // Default General list
  String _selectedLanguage = 'General';

  // Firebase collections for each language
  Map<String, CollectionReference> _languageCollections = {};

  // Google Translate API
  final String _googleTranslateApiKey = 'AIzaSyDPijw5ElVuJfSPjkVNDYdrctZtXRRuy9Q';

  // Translation cache to avoid repeated API calls
  Map<String, String> _translationCache = {};

  // Common language codes for quick access
  final Map<String, String> _commonLanguages = {
    'ES': 'Spanish',
    'FR': 'French',
    'DE': 'German',
    'IT': 'Italian',
    'PT': 'Portuguese',
    'RU': 'Russian',
    'JA': 'Japanese',
    'KO': 'Korean',
    'ZH': 'Chinese',
    'AR': 'Arabic',
    'HI': 'Hindi',
    'NL': 'Dutch',
    'SV': 'Swedish',
    'NO': 'Norwegian',
    'DA': 'Danish',
  };

  @override
  void initState() {
    super.initState();
    // Legacy phrase collection via adapter (same Firestore paths as before).
    _phrasesCollection =
        _vocabularyRepository.phrasesCollectionForCurrentUser();

    _initializeLanguageCollections();
    _loadLanguageList();

    // Initialize Ads
    _bannerAd = BannerAd(
      adUnitId: 'ca-app-pub-1855943891346468/9330288668',
      request: AdRequest(),
      size: AdSize.banner,
      listener: BannerAdListener(
        onAdLoaded: (ad) {
          setState(() {
            _isBannerAdReady = true;
            _showWelcomeDialog();
          });
        },
        onAdFailedToLoad: (ad, error) {
          print('Failed to load a banner ad: $error');
          ad.dispose();
        },
      ),
    );
    _bannerAd.load();
    _startTitleSwitch();
    _loadInterstitialAd();
  }

  void _initializeLanguageCollections() {
    // Initialize General collection (for existing phrases) via adapter
    _languageCollections['General'] =
        _vocabularyRepository.phrasesCollectionForCurrentUser();
  }

  void _createLanguageCollection(String languageCode) {
    _languageCollections[languageCode] =
        _vocabularyRepository.languagePhrasesCollection(languageCode);
  }

  void _loadLanguageList() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    List<String>? savedLanguages = prefs.getStringList('languageList');
    String? savedSelectedLanguage = prefs.getString('selectedLanguage');

    if (savedLanguages != null && savedLanguages.isNotEmpty) {
      setState(() {
        _languageList = savedLanguages;
        _selectedLanguage = savedSelectedLanguage ?? _languageList.first;
      });

      // Initialize collections for all saved languages
      for (String language in _languageList) {
        if (language != 'General') {
          _createLanguageCollection(language);
        }
      }
    } else {
      // First time - check if user has existing phrases and migrate them
      _migrateExistingPhrases();
    }
  }

  void _migrateExistingPhrases() async {
    try {
      // Check if there are any existing phrases without language field
      final snapshot = await _phrasesCollection.limit(1).get();

      if (snapshot.docs.isNotEmpty) {
        // User has existing phrases, migrate them to General
        final allPhrases = await _phrasesCollection.get();
        int migratedCount = 0;

        for (var doc in allPhrases.docs) {
          final data = doc.data() as Map<String, dynamic>;

          // If phrase doesn't have language field, it's an old phrase
          if (!data.containsKey('language')) {
            await doc.reference.update({'language': 'General'});
            migratedCount++;
          }
        }

        print('Migrated $migratedCount existing phrases to General list');
      }
    } catch (error) {
      print('Error migrating phrases: $error');
    }
  }

  Future<String> _translateText(String text, String sourceLanguage) async {
    // Don't translate if it's already English
    if (sourceLanguage == 'EN') {
      return text;
    }

    // For General list, we'll translate all phrases to English
    // For other language lists (ES, FR, DE, etc.), translate from that language to English
    String actualSourceLanguage = sourceLanguage;

    if (sourceLanguage == 'General') {
      // For General list, we'll try to auto-detect the language
      // For now, we'll use a simple approach - you can enhance this later
      actualSourceLanguage = 'es'; // Default to Spanish for now, can be enhanced later
    }

    // Check cache first
    String cacheKey = '${actualSourceLanguage}_${text}';
    if (_translationCache.containsKey(cacheKey)) {
      return _translationCache[cacheKey]!;
    }

    try {
      final String url = 'https://translation.googleapis.com/language/translate/v2?key=$_googleTranslateApiKey';

      final response = await http.post(
        Uri.parse(url),
        headers: {
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'q': text,
          'source': actualSourceLanguage.toLowerCase(),
          'target': 'en',
        }),
      );

      if (response.statusCode == 200) {
        final Map<String, dynamic> data = jsonDecode(response.body);
        String translatedText = data['data']['translations'][0]['translatedText'];

        // Decode HTML entities
        print('Raw translation: $translatedText');
        translatedText = _decodeHtmlEntities(translatedText);
        print('Decoded translation: $translatedText');

        // Cache the translation
        _translationCache[cacheKey] = translatedText;

        return translatedText;
      } else {
        print('Translation API error: ${response.statusCode}');
        print('Response body: ${response.body}');
        print('Request URL: $url');
        print('Source language: $actualSourceLanguage');
        print('Text to translate: $text');
        return text; // Return original text if translation fails
      }
    } catch (error) {
      print('Translation error: $error');
      return text; // Return original text if translation fails
    }
  }

  String _decodeHtmlEntities(String text) {
    // Common HTML entities that might appear in translations
    return text
        .replaceAll('&#39;', "'")  // apostrophe
        .replaceAll('&quot;', '"')  // double quote
        .replaceAll('&amp;', '&')   // ampersand
        .replaceAll('&lt;', '<')    // less than
        .replaceAll('&gt;', '>')    // greater than
        .replaceAll('&apos;', "'")  // apostrophe (alternative)
        .replaceAll('&nbsp;', ' ')  // non-breaking space
        .replaceAll('&hellip;', '...')  // ellipsis
        .replaceAll('&mdash;', '—')  // em dash
        .replaceAll('&ndash;', '–'); // en dash
  }

  Stream<QuerySnapshot> _getStreamForSelectedLanguage() {
    if (_selectedLanguage == 'General') {
      // For General, show all phrases from the main phrases collection
      // This includes both old phrases (without language field) and new ones marked as General
      return _phrasesCollection.snapshots();
    } else {
      // Ensure the collection exists for this language
      if (!_languageCollections.containsKey(_selectedLanguage)) {
        _createLanguageCollection(_selectedLanguage);
      }
      return _languageCollections[_selectedLanguage]!.snapshots();
    }
  }

  void _saveLanguageList() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('languageList', _languageList);
    await prefs.setString('selectedLanguage', _selectedLanguage);
  }

  void _startTitleSwitch() {
    _timer = Timer.periodic(Duration(seconds: 20), (timer) {
      setState(() {
        _isFirstTitle = !_isFirstTitle;
        _currentTitle = _isFirstTitle ? "Memento Meminisse" : "Remember to Remember";
      });
    });
  }

  void _loadInterstitialAd() {
    InterstitialAd.load(
      adUnitId: 'ca-app-pub-1855943891346468/8435216806',
      request: AdRequest(),
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (ad) {
          _interstitialAd = ad;
          _isInterstitialAdReady = true;
        },
        onAdFailedToLoad: (error) {
          print('Failed to load an interstitial ad: ${error.message}');
        },
      ),
    );
  }

  void _showInterstitialAd() {
    if (_isInterstitialAdReady) {
      _interstitialAd.show();
    } else {
      print('Interstitial ad is not ready yet');
    }
  }

  void _addLanguage() {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text('Add New Language'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: _languageController,
                decoration: InputDecoration(
                  labelText: 'Language Code (e.g., ES, FR, DE)',
                  hintText: 'Enter 2-letter code',
                ),
                textCapitalization: TextCapitalization.characters,
                maxLength: 2,
              ),
              SizedBox(height: 16),
              Text('Common Languages:', style: TextStyle(fontWeight: FontWeight.bold)),
              SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: _commonLanguages.entries
                    .where((entry) => !_languageList.contains(entry.key))
                    .map((entry) => GestureDetector(
                  onTap: () {
                    _languageController.text = entry.key;
                  },
                  child: Chip(
                    label: Text('${entry.key} (${entry.value})'),
                    backgroundColor: Colors.indigoAccent.withOpacity(0.1),
                  ),
                )).toList(),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
                _languageController.clear();
              },
              child: Text('Cancel'),
            ),
            TextButton(
              onPressed: () {
                String languageCode = _languageController.text.trim().toUpperCase();
                if (languageCode.isNotEmpty &&
                    languageCode.length == 2 &&
                    !_languageList.contains(languageCode)) {

                  // Create Firebase collection for this language
                  _createLanguageCollection(languageCode);

                  setState(() {
                    _languageList.add(languageCode);
                    _selectedLanguage = languageCode;
                  });
                  _saveLanguageList();

                  print('Created collection: ${languageCode}phrases');
                }
                Navigator.of(context).pop();
                _languageController.clear();
              },
              child: Text('Add'),
            ),
          ],
        );
      },
    );
  }

  void _removeLanguage(String languageCode) {
    if (_languageList.length > 1 && languageCode != 'General') {
      showDialog(
        context: context,
        builder: (context) {
          return AlertDialog(
            title: Text('Remove Language'),
            content: Text('Are you sure you want to remove "$languageCode"? This will delete all phrases in this language.'),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text('Cancel'),
              ),
              TextButton(
                onPressed: () async {
                  // Delete all phrases for this language from its specific collection
                  if (_languageCollections.containsKey(languageCode)) {
                    final snapshot = await _languageCollections[languageCode]!.get();

                    for (var doc in snapshot.docs) {
                      await doc.reference.delete();
                    }

                    // Remove the collection reference
                    _languageCollections.remove(languageCode);
                  }

                  setState(() {
                    _languageList.remove(languageCode);
                    if (_selectedLanguage == languageCode) {
                      _selectedLanguage = _languageList.first;
                    }
                  });
                  _saveLanguageList();
                  Navigator.of(context).pop();

                  print('Removed collection: ${languageCode}phrases');
                },
                child: Text('Remove', style: TextStyle(color: Colors.red)),
              ),
            ],
          );
        },
      );
    }
  }

  void _addPhrase() {
    String phrase = _phraseController.text.trim();

    if (phrase.isNotEmpty) {
      _savePhraseToFirestore(phrase, null);
      _phraseController.clear();
    } else {
      print("No phrase entered");
    }
  }

  void _savePhraseToFirestore(String phrase, String? translation) async {
    try {
      final userId = FirebaseAuth.instance.currentUser?.uid;
      if (userId == null) {
        print("User not logged in.");
        return;
      }

      // Get the appropriate collection for the selected language
      CollectionReference targetCollection;

      if (_selectedLanguage == 'General') {
        targetCollection = _phrasesCollection;
      } else {
        // Ensure the collection exists for this language
        if (!_languageCollections.containsKey(_selectedLanguage)) {
          _createLanguageCollection(_selectedLanguage);
        }
        targetCollection = _languageCollections[_selectedLanguage]!;
      }

      DocumentReference docRef = await targetCollection.add({
        'phrase': phrase,
        'language': _selectedLanguage, // This will be the list name (ES, FR, DE, General, etc.)
        'timestamp': FieldValue.serverTimestamp(),
      });

      print('Phrase added successfully to $_selectedLanguage collection with ID: ${docRef.id}');
      print('Current selected language: $_selectedLanguage');
      print('Target collection path: ${targetCollection.path}');
    } catch (error) {
      print('Failed to add phrase: $error');
    }
  }

  void _deletePhrase(String phraseId) {
    // Delete from the appropriate collection
    if (_selectedLanguage == 'General') {
      _phrasesCollection.doc(phraseId).delete();
    } else {
      // Ensure the collection exists for this language
      if (!_languageCollections.containsKey(_selectedLanguage)) {
        _createLanguageCollection(_selectedLanguage);
      }
      _languageCollections[_selectedLanguage]!.doc(phraseId).delete();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _bannerAd.dispose();
    _languageController.dispose();
    super.dispose();
  }

  Future<void> _showWelcomeDialog() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    bool? isFirstLaunch = prefs.getBool('isFirstLaunch');

    if (isFirstLaunch == null || isFirstLaunch) {
      showDialog(
        context: context,
        builder: (context) {
          return AlertDialog(
            title: Text('Welcome to Memoria!'),
            content: Text(
              'Welcome to Memoria, a language learning app where you can learn new phrases by having them sent back to you daily as notifications. '
                  'This will create repetition of the words and, in time, allow you to know and grasp the words on your own! '
                  'To begin, simply start adding phrases to your collection. You can now create different language lists to organize your learning! Happy Learning! :)',
            ),
            actions: [
              TextButton(
                onPressed: () {
                  Navigator.of(context).pop();
                  prefs.setBool('isFirstLaunch', false);
                },
                child: Text('Got it!'),
              ),
            ],
          );
        },
      );
    }
  }

  int _selectedIndex = 1;

  void _onItemTapped(int index) {
    setState(() {
      _selectedIndex = index;
    });
    switch (index) {
      case 0:
        Navigator.pushReplacementNamed(context, PhraseManagementScreen.id);
        break;
      case 1:
        break;
      case 2:
        Navigator.pushReplacementNamed(context, AppSettings.id);
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final screenHeight = MediaQuery.of(context).size.height;

    return GestureDetector(
      onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
      child: Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(
          automaticallyImplyLeading: false,
          backgroundColor: Colors.indigoAccent,
          title: Text(
            _currentTitle,
            style: TextStyle(color: Colors.white),
          ),
          actions: <Widget>[
            GestureDetector(
              child: Padding(
                padding: const EdgeInsets.only(right: 8.0),
                child: Icon(
                  Icons.g_translate_rounded,
                  color: Colors.white,
                ),
              ),
              onTap: () {
                Navigator.pushNamed(context, TranslationsPage.id);
                _showInterstitialAd();
              },
            ),
          ],
        ),
        bottomNavigationBar: WaterDropNavBar(
          backgroundColor: Colors.white,
          onItemSelected: _onItemTapped,
          selectedIndex: _selectedIndex,
          barItems: [
            BarItem(
              filledIcon: Icons.add_circle,
              outlinedIcon: Icons.add_circle_outline_rounded,
            ),
            BarItem(
              filledIcon: Icons.home,
              outlinedIcon: Icons.home_outlined,
            ),
            BarItem(
              filledIcon: Icons.menu_open_sharp,
              outlinedIcon: Icons.menu,
            ),
          ],
        ),
        body: Column(
          children: <Widget>[
            if (_isBannerAdReady)
              Container(
                alignment: Alignment.center,
                child: AdWidget(ad: _bannerAd),
                width: _bannerAd.size.width.toDouble(),
                height: _bannerAd.size.height.toDouble(),
              ),
            RandomPhraseWidget(),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 22.0, vertical: 8.0),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.transparent,
                        borderRadius: BorderRadius.circular(30),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.grey.withOpacity(0.5),
                            spreadRadius: 2,
                            blurRadius: 5,
                            offset: Offset(0, 3),
                          ),
                        ],
                      ),
                      child: TextField(
                        controller: _phraseController,
                        decoration: InputDecoration(
                          labelText: 'Enter your phrase',
                          labelStyle: TextStyle(color: Colors.indigoAccent),
                          fillColor: Colors.white,
                          filled: true,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(13),
                            borderSide: BorderSide(
                              color: Colors.indigoAccent,
                              width: 2,
                            ),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(13),
                            borderSide: BorderSide(
                              color: Colors.indigoAccent,
                              width: 2,
                            ),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(13),
                            borderSide: BorderSide(
                              color: Colors.indigoAccent,
                              width: 2,
                            ),
                          ),
                          contentPadding: EdgeInsets.symmetric(vertical: 16, horizontal: 16),
                        ),
                      ),
                    ),
                  ),
                  SizedBox(width: 10),
                  Container(
                    width: screenWidth * 0.12,
                    decoration: BoxDecoration(
                      color: Colors.indigoAccent,
                      borderRadius: BorderRadius.circular(13),
                      border: Border.all(
                        color: Colors.white,
                        width: 2.0,
                        style: BorderStyle.solid,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.indigoAccent.withOpacity(0.5),
                          spreadRadius: 2,
                          blurRadius: 5,
                          offset: Offset(0, 3),
                        ),
                      ],
                    ),
                    child: IconButton(
                      icon: Icon(Icons.send),
                      color: Colors.white,
                      onPressed: _addPhrase,
                    ),
                  ),
                ],
              ),
            ),
            // Language Selection Row
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 22.0, vertical: 8.0),
              child: Container(
                height: 50,
                child: Row(
                  children: [
                    Expanded(
                      child: ListView.builder(
                        scrollDirection: Axis.horizontal,
                        itemCount: _languageList.length + 1,
                        itemBuilder: (context, index) {
                          if (index == _languageList.length) {
                            // Add button
                            return Padding(
                              padding: const EdgeInsets.only(right: 8.0),
                              child: GestureDetector(
                                onTap: _addLanguage,
                                child: Container(
                                  padding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                  decoration: BoxDecoration(
                                    color: Colors.grey.shade300,
                                    borderRadius: BorderRadius.circular(25),
                                    border: Border.all(
                                      color: Colors.indigoAccent,
                                      width: 1,
                                    ),
                                  ),
                                  child: Icon(
                                    Icons.add,
                                    color: Colors.indigoAccent,
                                    size: 20,
                                  ),
                                ),
                              ),
                            );
                          }

                          String language = _languageList[index];
                          bool isSelected = language == _selectedLanguage;

                          return Padding(
                            padding: const EdgeInsets.only(right: 8.0),
                            child: GestureDetector(
                              onTap: () {
                                setState(() {
                                  _selectedLanguage = language;
                                });
                                _saveLanguageList();
                              },
                              onLongPress: () => _removeLanguage(language),
                              child: Container(
                                padding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                decoration: BoxDecoration(
                                  color: isSelected ? Colors.indigoAccent : Colors.white,
                                  borderRadius: BorderRadius.circular(25),
                                  border: Border.all(
                                    color: Colors.indigoAccent,
                                    width: 2,
                                  ),
                                ),
                                child: Text(
                                  language,
                                  style: TextStyle(
                                    color: isSelected ? Colors.white : Colors.indigoAccent,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: StreamBuilder<QuerySnapshot>(
                stream: _getStreamForSelectedLanguage(),
                builder: (context, snapshot) {
                  if (!snapshot.hasData) {
                    return Center(child: CircularProgressIndicator());
                  }

                  print('Stream data: ${snapshot.data!.docs.length} documents found');
                  if (snapshot.data!.docs.isEmpty) {
                    return Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            _selectedLanguage == 'General' ? Icons.folder : Icons.language,
                            size: 64,
                            color: Colors.grey.shade400,
                          ),
                          SizedBox(height: 16),
                          Text(
                            _selectedLanguage == 'General'
                                ? 'No phrases in your General list yet'
                                : 'No phrases yet for $_selectedLanguage',
                            style: TextStyle(
                              fontSize: 18,
                              color: Colors.grey.shade600,
                            ),
                          ),
                          SizedBox(height: 8),
                          Text(
                            _selectedLanguage == 'General'
                                ? 'Add phrases to your main collection or create language-specific lists!'
                                : 'Start adding phrases to build your vocabulary!',
                            style: TextStyle(
                              fontSize: 14,
                              color: Colors.grey.shade500,
                            ),
                          ),
                        ],
                      ),
                    );
                  }

                  return Padding(
                    padding: const EdgeInsets.all(10.0),
                    child: ListView.builder(
                      itemCount: snapshot.data!.docs.length,
                      itemBuilder: (context, index) {
                        final phrase = snapshot.data!.docs[index];
                        final data = phrase.data() as Map<String, dynamic>?;
                        final phraseText = data?['phrase'] ?? 'No phrase';
                        final userTranslation = data?['translation'];

                        return FutureBuilder<String>(
                          // Translate from the list language (ES, FR, DE, etc.) to English
                          // For General list, auto-detect the source language
                          future: _translateText(phraseText, data?['language'] ?? _selectedLanguage),
                          builder: (context, translationSnapshot) {
                            String displayTranslation = '';
                            bool isTranslating = false;
                            // Show translation for all non-English lists and General list
                            bool shouldShowTranslation = (data?['language'] ?? _selectedLanguage) != 'EN';

                            if (translationSnapshot.connectionState == ConnectionState.waiting) {
                              isTranslating = true;
                              displayTranslation = 'Translating...';
                            } else if (translationSnapshot.hasData) {
                              displayTranslation = translationSnapshot.data!;
                            } else {
                              displayTranslation = phraseText; // Fallback to original
                            }

                            return Card(
                              color: Colors.white,
                              elevation: 4,
                              margin: EdgeInsets.symmetric(vertical: 8, horizontal: 16),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(15),
                                side: BorderSide(
                                  color: Colors.indigoAccent,
                                  width: 2,
                                ),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.all(16.0),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    // Original phrase
                                    Row(
                                      children: [
                                        Container(
                                          padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                          decoration: BoxDecoration(
                                            color: Colors.indigoAccent,
                                            borderRadius: BorderRadius.circular(12),
                                          ),
                                          child: Text(
                                            data?['language'] ?? _selectedLanguage,
                                            style: TextStyle(
                                              color: Colors.white,
                                              fontSize: 12,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ),
                                        SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            phraseText,
                                            style: TextStyle(
                                              fontSize: 18,
                                              fontWeight: FontWeight.bold,
                                              color: Colors.black87,
                                            ),
                                          ),
                                        ),
                                        IconButton(
                                          icon: Icon(
                                            Icons.delete,
                                            color: Colors.red.shade400,
                                          ),
                                          onPressed: () => _deletePhrase(phrase.id),
                                        ),
                                      ],
                                    ),

                                    SizedBox(height: 12),

                                    // Divider
                                    Container(
                                      height: 1,
                                      width: double.infinity,
                                      color: Colors.grey.shade300,
                                    ),

                                    // Only show translation section for non-English/General phrases
                                    if (shouldShowTranslation) ...[
                                      SizedBox(height: 12),

                                      // Divider
                                      Container(
                                        height: 1,
                                        width: double.infinity,
                                        color: Colors.grey.shade300,
                                      ),

                                      SizedBox(height: 12),

                                      // English translation
                                      Row(
                                        children: [
                                          Container(
                                            padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                            decoration: BoxDecoration(
                                              color: Colors.green.shade400,
                                              borderRadius: BorderRadius.circular(12),
                                            ),
                                            child: Text(
                                              'EN',
                                              style: TextStyle(
                                                color: Colors.white,
                                                fontSize: 12,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          ),
                                          SizedBox(width: 8),
                                          Expanded(
                                            child: isTranslating
                                                ? Row(
                                              children: [
                                                SizedBox(
                                                  width: 16,
                                                  height: 16,
                                                  child: CircularProgressIndicator(
                                                    strokeWidth: 2,
                                                    valueColor: AlwaysStoppedAnimation<Color>(
                                                      Colors.indigoAccent,
                                                    ),
                                                  ),
                                                ),
                                                SizedBox(width: 8),
                                                Text(
                                                  displayTranslation,
                                                  style: TextStyle(
                                                    fontSize: 16,
                                                    color: Colors.grey.shade600,
                                                    fontStyle: FontStyle.italic,
                                                  ),
                                                ),
                                              ],
                                            )
                                                : Text(
                                              displayTranslation,
                                              style: TextStyle(
                                                fontSize: 16,
                                                color: Colors.grey.shade700,
                                                fontStyle: FontStyle.italic,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            );
                          },
                        );
                      },
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}