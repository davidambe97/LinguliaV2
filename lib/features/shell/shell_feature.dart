/// In-shell destinations that keep the persistent Add · Home · Menu nav.
enum ShellFeature {
  dictionary,
  collections,
  remember,
  gamesHub,
  aiPractice,
  progress,
  settings,
}

extension ShellFeatureX on ShellFeature {
  String get label {
    switch (this) {
      case ShellFeature.dictionary:
        return 'Dictionary';
      case ShellFeature.collections:
        return 'Collections';
      case ShellFeature.remember:
        return 'Remember';
      case ShellFeature.gamesHub:
        return 'Games Hub';
      case ShellFeature.aiPractice:
        return 'AI Practice';
      case ShellFeature.progress:
        return 'Progress';
      case ShellFeature.settings:
        return 'Settings';
    }
  }
}
