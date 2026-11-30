import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

/// Firebase platform configuration generated for `playchessonline-prod`.
class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      return web;
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
        return ios;
      case TargetPlatform.macOS:
        return macos;
      case TargetPlatform.windows:
        return web;
      case TargetPlatform.linux:
        return web;
      default:
        throw UnsupportedError(
          'DefaultFirebaseOptions are not supported for this platform.',
        );
    }
  }

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyA9Bkw4L-yuvYWZQacmXTisSFWPuKgr-HA',
    appId: '1:293465422065:web:a26ff2876ee44e6b80d150',
    messagingSenderId: '293465422065',
    projectId: 'playchessonline-prod',
    authDomain: 'playchessonline-prod.firebaseapp.com',
    storageBucket: 'playchessonline-prod.firebasestorage.app',
  );

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyDfHmyRQWkU21TfrCJRwooBEOSeylKc57c',
    appId: '1:293465422065:android:3854efc052a31e0c80d150',
    messagingSenderId: '293465422065',
    projectId: 'playchessonline-prod',
    storageBucket: 'playchessonline-prod.firebasestorage.app',
  );

  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: 'AIzaSyDaLDKbHvjkyveF3Rx7H_OdrLydcbcYdPI',
    appId: '1:293465422065:ios:4126ceabd3811baf80d150',
    messagingSenderId: '293465422065',
    projectId: 'playchessonline-prod',
    storageBucket: 'playchessonline-prod.firebasestorage.app',
    iosClientId:
        '293465422065-kvl9s2das782meioskljob1e5pdugsi0.apps.googleusercontent.com',
    iosBundleId: 'com.example.playchessonlineApp',
  );

  static const FirebaseOptions macos = ios;
}
