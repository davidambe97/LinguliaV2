import 'package:flutter/material.dart';
import 'package:LingoMate/theme/app_theme.dart';
import '../../const/constants.dart';
import 'AppSettingsNew.dart';
import 'Login.dart';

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
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final lingulia = linguliaColorsOf(context);

    return Scaffold(
      appBar: AppBar(
        centerTitle: true,
        title: const Text('Lingulia'),
        actions: [
          IconButton(
            tooltip: 'Appearance & settings',
            icon: const Icon(Icons.palette_outlined),
            onPressed: () {
              Navigator.of(context).pushNamed(AppSettings.id);
            },
          ),
        ],
      ),
      body: GradientBackground(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            if (!widget.firebaseInitialized)
              Container(
                color: scheme.error,
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                child: Text(
                  'Login blocked: Firebase is not initialized for this build.',
                  style: TextStyle(color: scheme.onError, fontSize: 13),
                ),
              ),
            const SizedBox(height: 24),
            Center(
              child: Text(
                'Learning Made Simple',
                style: TextStyle(
                  color: scheme.onSurface.withValues(alpha: 0.95),
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Center(
              child: Text(
                subtitleNoSpace,
                style: TextStyle(
                  color: lingulia.mutedText,
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            const SizedBox(height: 48),
            Padding(
              padding: const EdgeInsets.all(8.0),
              child: Container(
                margin: const EdgeInsets.only(bottom: 24),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: lingulia.heroAccent.withValues(alpha: 0.45),
                      blurRadius: 28,
                      spreadRadius: 2,
                    ),
                  ],
                ),
                child: CircleAvatar(
                  minRadius: 15,
                  maxRadius: 110,
                  backgroundColor: lingulia.cardFill,
                  child: Image.asset(
                    'assets/image/globeLogo.png',
                    height: 240,
                  ),
                ),
              ),
            ),
            const Spacer(),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 28),
              child: ElevatedButton(
                onPressed: () {
                  if (!widget.firebaseInitialized) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Login unavailable until Firebase is configured.',
                        ),
                        duration: Duration(seconds: 6),
                      ),
                    );
                    return;
                  }
                  Navigator.of(context).pushReplacementNamed(LoginScreen.id);
                },
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                ),
                child: const Text('Get Started'),
              ),
            ),
            TextButton(
              onPressed: () {
                if (!widget.firebaseInitialized) return;
                Navigator.of(context).pushReplacementNamed(LoginScreen.id);
              },
              child: Text(
                'I Already Have an Account',
                style:
                    TextStyle(color: scheme.onSurface.withValues(alpha: 0.85)),
              ),
            ),
            const SizedBox(height: 28),
          ],
        ),
      ),
    );
  }
}
