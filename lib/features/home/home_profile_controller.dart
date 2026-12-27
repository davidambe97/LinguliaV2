import 'package:flutter/foundation.dart';

/// Notifies Home when the profile picture or Word of the Day collection changes.
class HomeProfileController extends ChangeNotifier {
  void notifyChanged() => notifyListeners();
}

final homeProfileController = HomeProfileController();
