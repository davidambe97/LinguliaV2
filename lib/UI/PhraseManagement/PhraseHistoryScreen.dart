import 'dart:io';
import 'package:csv/csv.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart'; // Import this package
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

class PhraseHistoryScreen extends StatefulWidget {
  static const String id = 'PhraseHistory';

  @override
  State<PhraseHistoryScreen> createState() => _PhraseHistoryScreenState();
}

class _PhraseHistoryScreenState extends State<PhraseHistoryScreen> {
  late CollectionReference _phrasesCollection;

  @override
  void initState() {
    super.initState();
    final String userID = FirebaseAuth.instance.currentUser!.uid;
    _phrasesCollection = FirebaseFirestore.instance
        .collection('users')
        .doc(userID)
        .collection('phrases');
  }

  // Function to download/export phrases
  void _downloadPhrases() async {
    try {
      // Step 1: Fetch the data from Firestore
      final querySnapshot = await _phrasesCollection.get();
      final phrases = querySnapshot.docs;

      // Step 2: Prepare CSV data
      List<List<dynamic>> csvData = [
        ['Phrase', 'Translation'], // CSV header
        ...phrases.map((doc) {
          final data = doc.data() as Map<String, dynamic>;
          final phrase = data['phrase'] ?? 'No phrase';
          final translation = data['translation'] ?? 'No translation';
          return [phrase, translation];
        }).toList(),
      ];

      // Convert data to CSV format
      String csvContent = const ListToCsvConverter().convert(csvData);

      // Step 3: Save CSV to a local file
      final directory = await getApplicationDocumentsDirectory();
      final filePath = '${directory.path}/phrases.csv';
      final file = File(filePath);
      await file.writeAsString(csvContent);

      // Step 4: Share the file using ShareXFiles
      final xFile = XFile(filePath, name: basename(filePath));
      await Share.shareXFiles([xFile], text: 'Here is my phrases list!');

    } catch (e) {
      print('Error generating CSV file: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.indigoAccent,
        title: Text('Phrase History'),
        actions: [
          IconButton(
            icon: Icon(Icons.download),
            onPressed: _downloadPhrases,
          ),
        ],
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: _phrasesCollection.snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return Center(child: CircularProgressIndicator());
          }

          final phrases = snapshot.data!.docs;

          return Padding(
            padding: const EdgeInsets.all(10.0),
            child: ListView.builder(
              itemCount: phrases.length,
              itemBuilder: (context, index) {
                final phraseData = phrases[index].data() as Map<String, dynamic>?;

                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  phraseData?['phrase'] ?? 'No phrase',
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.indigoAccent,
                                  ),
                                ),
                                SizedBox(height: 4),
                                Text(
                                  phraseData?['translation'] ?? 'No translation',
                                  style: TextStyle(
                                    fontSize: 16,
                                    color: Colors.grey[700],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      Divider(color: Colors.grey[300], thickness: 1),
                    ],
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}
