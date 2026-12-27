import 'package:shared_preferences/shared_preferences.dart';

enum PronunciationSpeed { slow, normal, fast }

const _speedKey = 'phraseSpeech.pronunciationSpeed';

Future<PronunciationSpeed> loadPronunciationSpeed() async {
  final prefs = await SharedPreferences.getInstance();
  final saved = prefs.get(_speedKey);
  return PronunciationSpeed.values.firstWhere(
    (speed) => speed.name == saved,
    orElse: () => PronunciationSpeed.normal,
  );
}

Future<void> savePronunciationSpeed(PronunciationSpeed speed) async {
  final prefs = await SharedPreferences.getInstance();
  if (!await prefs.setString(_speedKey, speed.name)) {
    throw StateError('Could not save pronunciation speed.');
  }
}

extension PronunciationSpeechRate on PronunciationSpeed {
  double get webRate => switch (this) {
        PronunciationSpeed.slow => 0.75,
        PronunciationSpeed.normal => 1.0,
        PronunciationSpeed.fast => 1.25,
      };

  // FlutterTts maps Android's normal rate (1.0) to 0.5, which is also the
  // default AVSpeechUtterance rate on iOS.
  double get nativeRate => webRate / 2;
}
