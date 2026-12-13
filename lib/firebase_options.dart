import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

/// Firebase configuration supplied at build time so no project keys are
/// committed to the repository.
///
/// Example for web:
/// flutter run -d chrome \
///   --dart-define=FIREBASE_API_KEY=... \
///   --dart-define=FIREBASE_PROJECT_ID=... \
///   --dart-define=FIREBASE_MESSAGING_SENDER_ID=... \
///   --dart-define=FIREBASE_APP_ID=...
///
/// Add FIREBASE_AUTH_DOMAIN if it differs from
/// `<projectId>.firebaseapp.com`. For Android or iOS builds, pass the matching
/// app id with FIREBASE_APP_ID_ANDROID or FIREBASE_APP_ID_IOS.
class CampusFirebaseOptions {
  static const _apiKey = String.fromEnvironment('FIREBASE_API_KEY');
  static const _projectId = String.fromEnvironment('FIREBASE_PROJECT_ID');
  static const _senderId = String.fromEnvironment(
    'FIREBASE_MESSAGING_SENDER_ID',
  );
  static const _appId = String.fromEnvironment('FIREBASE_APP_ID');
  static const _webAppId = String.fromEnvironment('FIREBASE_APP_ID_WEB');
  static const _androidAppId = String.fromEnvironment(
    'FIREBASE_APP_ID_ANDROID',
  );
  static const _iosAppId = String.fromEnvironment('FIREBASE_APP_ID_IOS');
  static const _authDomain = String.fromEnvironment('FIREBASE_AUTH_DOMAIN');
  static const _storageBucket = String.fromEnvironment(
    'FIREBASE_STORAGE_BUCKET',
  );

  static String get _platformAppId {
    final override =
        kIsWeb
            ? _webAppId
            : switch (defaultTargetPlatform) {
              TargetPlatform.android => _androidAppId,
              TargetPlatform.iOS || TargetPlatform.macOS => _iosAppId,
              _ => '',
            };
    return override.isNotEmpty ? override : _appId;
  }

  /// Null when the build was not given enough values to reach Firebase.
  static FirebaseOptions? get current {
    final appId = _platformAppId;
    if (_apiKey.isEmpty ||
        _projectId.isEmpty ||
        _senderId.isEmpty ||
        appId.isEmpty) {
      return null;
    }
    return FirebaseOptions(
      apiKey: _apiKey,
      appId: appId,
      messagingSenderId: _senderId,
      projectId: _projectId,
      authDomain:
          _authDomain.isEmpty ? '$_projectId.firebaseapp.com' : _authDomain,
      storageBucket:
          _storageBucket.isEmpty ? '$_projectId.appspot.com' : _storageBucket,
    );
  }
}
