import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:LingoMate/core/auth/auth_service.dart';
import 'package:LingoMate/features/home/home_screen.dart';
import 'package:LingoMate/shared/constants/alert.dart';
import 'package:LingoMate/shared/constants/constants.dart';
import 'package:LingoMate/shared/models/user_profile.dart';
import 'package:LingoMate/shared/repositories/adapters/firestore_user_settings_repository.dart';

class RegistrationPage extends StatefulWidget {
  static const String id = 'RegistrationPage';

  @override
  _RegistrationPageState createState() => _RegistrationPageState();
}

class _RegistrationPageState extends State<RegistrationPage> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isLoading = false;
  String? _errorMessage;

  Future<void> _registerUser() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    if (_formKey.currentState!.validate()) {
      try {
        final userCredential = await authService.registerWithEmail(
          email: _emailController.text.trim(),
          password: _passwordController.text.trim(),
        );
        //User created successfully
        print('User registered: ${userCredential.user?.email}');
        final uid = userCredential.user?.uid;
        if (uid != null) {
          await FirestoreUserSettingsRepository().upsertProfile(
            UserProfile(
              id: uid,
              email: userCredential.user?.email,
              displayName: userCredential.user?.displayName,
            ),
          );
        }
        await _checkAndCreatePhrasesCollection(uid);
        // Navigate to the home page or dashboard
        if (!mounted) return;
        Navigator.pushReplacementNamed(context, HomeScreen.id);
      } on FirebaseAuthException catch (e) {
        if (!mounted) return;
        if (e.code == 'weak-password') {
          setState(() {
            _errorMessage = 'The password provided is too weak.';
          });
        } else if (e.code == 'email-already-in-use') {
          setState(() {
            _errorMessage = 'The account already exists for that email.';
          });
        }
      } catch (e) {
        if (!mounted) return;
        setState(() {
          _errorMessage = '$e An error occurred. Please try again.';
        });
      } finally {
        if (mounted) {
          setState(() {
            _isLoading = false;
          });
        }
      }
    } else {
      setState(() {
        _isLoading = false;
      });
    }
  }

  Future<void> _checkAndCreatePhrasesCollection(String? userId) async {
    if (userId == null) return;

    try {
      // Reference to the phrases collection for the specific user
      final phrasesCollectionRef = FirebaseFirestore.instance
          .collection('users')
          .doc(userId)
          .collection('phrases');

      // Query to check if any document exists in the phrases collection
      final querySnapshot = await phrasesCollectionRef.limit(1).get();

      // If the collection is empty, create an initial phrase document
      if (querySnapshot.docs.isEmpty) {
        await phrasesCollectionRef.doc('initialPhrase').set({
          'phrase': 'Welcome!' // Default phrase or you could leave it empty
        });
        print(
            'Created phrases collection for user $userId with an initial phrase.');
      } else {
        print('Phrases collection already exists for user $userId.');
      }
    } catch (e) {
      print('Error checking or creating phrases collection: $e');
    }
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
      child: Scaffold(
        backgroundColor: const Color(0xFFFFFFFF),
        appBar: AppBar(
          title: const Text('Register'),
          backgroundColor: const Color(0xFFFFFFFF),
        ),
        body: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Form(
            key: _formKey,
            child: Column(
              children: [
                const SizedBox(
                  height: 7,
                ),
                SpinningAnimationTwo(),
                const SizedBox(
                  height: 10,
                ),
                const Text(
                  regSubTitle,
                  style: TextStyle(
                    fontWeight: FontWeight.w500,
                    fontSize: 17,
                    color: Colors.indigoAccent,
                  ),
                ),
                const SizedBox(
                  height: 20,
                ),
                TextFormField(
                  controller: _emailController,
                  decoration: const InputDecoration(
                    labelText: 'Email',
                    prefixIcon: Icon(Icons.email_rounded, color: Colors.indigoAccent,),
                    contentPadding:
                    EdgeInsets.symmetric(vertical: 10.0, horizontal: 20.0),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.all(Radius.circular(32.0)),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderSide: BorderSide(color: primary, width: 1.0),
                      borderRadius: BorderRadius.all(Radius.circular(32.0)),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderSide: BorderSide(color: primary, width: 2.0),
                      borderRadius: BorderRadius.all(Radius.circular(32.0)),
                    ),
                  ),
                  keyboardType: TextInputType.emailAddress,
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return 'Please enter an email';
                    }
                    if (!RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$')
                        .hasMatch(value)) {
                      return 'Please enter a valid email';
                    }
                    return null;
                  },
                ),
                const SizedBox(
                  height: 16,
                ),
                TextFormField(
                  controller: _passwordController,
                  decoration: const InputDecoration(
                    labelText: 'Passsword',
                    prefixIcon: Icon(Icons.password, color: Colors.indigoAccent,),
                    contentPadding:
                    EdgeInsets.symmetric(vertical: 10.0, horizontal: 20.0),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.all(Radius.circular(32.0)),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderSide: BorderSide(color: primary, width: 1.0),
                      borderRadius: BorderRadius.all(Radius.circular(32.0)),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderSide: BorderSide(color: primary, width: 2.0),
                      borderRadius: BorderRadius.all(Radius.circular(32.0)),
                    ),
                  ),
                  obscureText: true,
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return 'Please enter a password';
                    }
                    if (value.length < 6) {
                      return 'Password must be at least 6 characters';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 20),
                if (_errorMessage != null)
                  Text(_errorMessage!, style: const TextStyle(color: Colors.red)),
                const SizedBox(height: 20),
                _isLoading
                    ? const CircularProgressIndicator()
                    : ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    foregroundColor: Colors.white,
                    backgroundColor: Colors.indigoAccent,
                    // Text color
                    padding: const EdgeInsets.symmetric(
                        horizontal: 24, vertical: 12),
                    // Button padding
                    shape: RoundedRectangleBorder(
                      borderRadius:
                      BorderRadius.circular(27.0), // Rounded corners
                    ),
                  ),
                  onPressed: _registerUser,
                  child: const Text('Register'),
                ),
                const SizedBox(height: 55),
                const Text(
                  '    Ready to start learning \n New languages with ease😃',
                  style: TextStyle(
                    fontWeight: FontWeight.w500,
                    fontSize: 17,
                    color: Colors.indigoAccent,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}