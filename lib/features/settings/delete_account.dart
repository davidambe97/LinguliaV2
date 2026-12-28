import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'package:LingoMate/features/auth/login_screen.dart';

class DeleteAccountPage extends StatelessWidget {
  static const String id = 'DeleteAccountPage';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        centerTitle: true,
        title: const Text('Delete account'),
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                'Are you sure you want to delete your account? This action cannot be undone.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 18),
              ),
              SizedBox(height: 20),
              ElevatedButton(
                onPressed: () async {
                  // Call a function to delete the user's account
                  bool success = await _deleteAccount();
                  if (success) {
                    // Navigate to the login screen
                    Navigator.of(context).pushReplacementNamed(LoginScreen.id);
                  } else {
                    // Show an error message
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Failed to delete account. Please try again later.')),
                    );
                  }
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.lightBlue, // Red color for a destructive action
                ),
                child: Text('Delete Account'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<bool> _deleteAccount() async {
    try {
      User? user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        await user.delete();
        return true;
      }
      return false;
    } catch (e) {
      return false;
    }
  }
}