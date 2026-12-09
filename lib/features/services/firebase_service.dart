import 'package:LingoMate/engines/notification/fcm_bootstrap.dart';

/// Legacy FCM helper — delegates to [FcmBootstrap] (web-safe soft-fail).
class FirebaseService {
  FirebaseService({FcmBootstrap? bootstrap})
      : _bootstrap = bootstrap ?? FcmBootstrap();

  final FcmBootstrap _bootstrap;

  Future<void> initializeFCM(String userId) => _bootstrap.maybeInit(userId);
}
