import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'dart:async';

class RandomPhraseWidget extends StatefulWidget {
  @override
  _RandomPhraseWidgetState createState() => _RandomPhraseWidgetState();
}

class _RandomPhraseWidgetState extends State<RandomPhraseWidget> {
  String _randomPhrase = 'Loading...';
  Timer? _timer; // Make timer nullable to handle cases where it may not be initialized
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  late CollectionReference _phrasesCollection;

  @override
  void initState() {
    super.initState();
    _fetchRandomPhrase(); // Fetch the initial phrase
    _startAutoRefresh();  // Start periodic refresh
  }

  @override
  void dispose() {
    _timer?.cancel(); // Cancel the timer safely if it exists
    super.dispose();
  }

  // Fetch a random phrase from Firestore
  Future<void> _fetchRandomPhrase() async {
    try {
      // Get the userID from Firebase Authentication
      final String userID = FirebaseAuth.instance.currentUser!.uid;
      _phrasesCollection = _firestore.collection('users').doc(userID).collection('phrases');

      // Fetch the phrases collection from Firestore
      QuerySnapshot snapshot = await _phrasesCollection.get();

      if (snapshot.docs.isNotEmpty) {
        // Use a Random generator to pick a random document from the snapshot
        Random random = Random();
        int randomIndex = random.nextInt(snapshot.docs.length);

        var randomDoc = snapshot.docs[randomIndex];
        if (mounted) { // Check if the widget is still mounted before calling setState
          setState(() {
            _randomPhrase = randomDoc['phrase'] ?? 'No phrase found';
          });
        }
      } else {
        if (mounted) {
          setState(() {
            _randomPhrase = "No phrases available";
          });
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _randomPhrase = "Error fetching phrase";
        });
      }
    }
  }

  // Start the timer to fetch a new phrase every 1.5–2 minutes
  void _startAutoRefresh() {
    _timer = Timer.periodic(Duration(minutes: 1, seconds: 30), (timer) {
      if (mounted) { // Check if the widget is still mounted before fetching a new phrase
        _fetchRandomPhrase();
      } else {
        _timer?.cancel(); // Cancel the timer if the widget is not mounted
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: Container(
        width: 350,
        decoration: BoxDecoration(
          color: Colors.indigoAccent,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: Colors.white,
            width: 2.0,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.grey.withOpacity(0.5),
              spreadRadius: 2,
              blurRadius: 5,
              offset: Offset(0, 3),
            ),
          ],
        ),
        padding: EdgeInsets.symmetric(vertical: 16, horizontal: 16),
        child: FutureBuilder<void>(
          future: Future.delayed(Duration.zero),
          builder: (context, snapshot) {
            if (_randomPhrase == 'Loading...') {
              return Center(child: CircularProgressIndicator());
            } else {
              return Text(
                _randomPhrase,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 18,
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              );
            }
          },
        ),
      ),
    );
  }
}
