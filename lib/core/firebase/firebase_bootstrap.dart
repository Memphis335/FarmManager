import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

/// Firebase is optional. Values come from `--dart-define` / `env/dart_defines.json`.
///
/// Real `google-services.json`, `GoogleService-Info.plist`, and a generated
/// `lib/firebase_options.dart` stay out of git. When these defines are empty the
/// app skips [Firebase.initializeApp] and push stays off.
abstract final class FirebaseBootstrap {
  static const projectId = String.fromEnvironment('FIREBASE_PROJECT_ID');
  static const apiKey = String.fromEnvironment('FIREBASE_API_KEY');
  static const messagingSenderId = String.fromEnvironment(
    'FIREBASE_MESSAGING_SENDER_ID',
  );
  static const appId = String.fromEnvironment('FIREBASE_APP_ID');
  static const androidAppId = String.fromEnvironment('FIREBASE_ANDROID_APP_ID');
  static const iosAppId = String.fromEnvironment('FIREBASE_IOS_APP_ID');
  static const webAppId = String.fromEnvironment('FIREBASE_WEB_APP_ID');
  static const iosBundleId = String.fromEnvironment(
    'FIREBASE_IOS_BUNDLE_ID',
    defaultValue: 'com.farmmanager.farmManager',
  );
  static const vapidKey = String.fromEnvironment('FIREBASE_VAPID_KEY');

  static String get resolvedAppId {
    if (kIsWeb && webAppId.isNotEmpty) return webAppId;
    if (!kIsWeb &&
        defaultTargetPlatform == TargetPlatform.android &&
        androidAppId.isNotEmpty) {
      return androidAppId;
    }
    if (!kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.iOS ||
            defaultTargetPlatform == TargetPlatform.macOS) &&
        iosAppId.isNotEmpty) {
      return iosAppId;
    }
    return appId;
  }

  static bool get isConfigured =>
      projectId.isNotEmpty &&
      apiKey.isNotEmpty &&
      messagingSenderId.isNotEmpty &&
      resolvedAppId.isNotEmpty;

  static FirebaseOptions? get options {
    if (!isConfigured) return null;
    return FirebaseOptions(
      apiKey: apiKey,
      appId: resolvedAppId,
      messagingSenderId: messagingSenderId,
      projectId: projectId,
      iosBundleId: iosBundleId,
      authDomain: '$projectId.firebaseapp.com',
    );
  }
}
