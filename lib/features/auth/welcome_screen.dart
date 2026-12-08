import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:LingoMate/shared/constants/constants.dart';
import 'package:LingoMate/features/auth/login_screen.dart';

class WelcomeScreen extends StatefulWidget {
  static const String id = 'WelcomeScreen';

  const WelcomeScreen({
    super.key,
    this.firebaseInitialized = true,
  });

  final bool firebaseInitialized;

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> {
  @override
  void initState() {
    super.initState();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        centerTitle: true,
        backgroundColor: Color(0xFF42A5F5),
        title: Text(
          'Remoria',
          style: TextStyle(
            color: whiteText,
          ),
        ),
      ),
      body: GradientBackground(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            if (!widget.firebaseInitialized)
              Container(
                color: Colors.red.shade700,
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                child: const Text(
                  'Login blocked: no Firebase Web app. In Console for project '
                  '903750963518 → Add app → Web, then share the web config '
                  '(appId must be 1:…:web:…) or run flutterfire configure.',
                  style: TextStyle(color: Colors.white, fontSize: 13),
                ),
              ),
            Center(
              child: Text(
                subtitle,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            SizedBox(
              height: 130,
            ),
            Padding(
              padding: const EdgeInsets.all(8.0),
              child: Container(
                margin: EdgeInsets.only(bottom: 40),
                child: CircleAvatar(
                  minRadius: 15,
                  maxRadius: 110,
                  child: Image.asset(
                    'assets/image/globeLogo.png',
                    height: 240,
                  ),
                ),
              ),
            ),
            SizedBox(height: 90),
            Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Container(
                  margin: EdgeInsets.only(top: 50),
                  child: GestureDetector(
                    child: Icon(
                      Icons.menu_book_rounded,
                      size: 60,
                      color: Colors.white,
                    ),
                    onTap: () {
                      if (!widget.firebaseInitialized) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Login unavailable: add a Firebase Web app in Console '
                              '(project 903750963518 → Add app → Web). iOS/Android '
                              'app IDs cannot be used for web preview login.',
                            ),
                            duration: Duration(seconds: 8),
                          ),
                        );
                        return;
                      }
                      Navigator.of(context)
                          .pushReplacementNamed(LoginScreen.id);
                    },
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
