import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class TranslationsPage extends StatefulWidget {
  static String id = 'TranslationScreen';

  @override
  _TranslationsPageState createState() => _TranslationsPageState();
}

class _TranslationsPageState extends State<TranslationsPage> {
  late CollectionReference _phrasesCollection;

  @override
  void initState() {
    super.initState();

    // Get the current user ID
    final String userID = FirebaseAuth.instance.currentUser!.uid;

    // Initialize _phrasesCollection with the user's phrases path
    _phrasesCollection = FirebaseFirestore.instance
        .collection('users')
        .doc(userID)
        .collection('phrases');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: true,
        backgroundColor: Colors.indigoAccent,
        title: Text(
          'Phrase List',
          style: TextStyle(color: Colors.white),
        ),
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: _phrasesCollection.snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return Center(child: CircularProgressIndicator());
          }

          final phrases = snapshot.data!.docs.where((doc) {
            final data = doc.data() as Map<String, dynamic>?;
            return data == null || data['archived'] != true;
          }).toList();

          return Padding(
            padding: const EdgeInsets.all(15.0),
            child: Column(
              children: [
                // Headers for the columns
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Original Phrase',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        'Translation',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ),
                Divider(),
                Expanded(
                  child: ListView.builder(
                    itemCount: phrases.length,
                    itemBuilder: (context, index) {
                      final data = phrases[index].data() as Map<String, dynamic>?;
                      final phrase = data?['phrase'] ?? 'No phrase';
                      final translation = data?['translation'] ?? 'No translation';

                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8.0),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(phrase),
                            ),
                            Expanded(
                              child: Text(translation),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}