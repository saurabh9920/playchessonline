import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:google_sign_in/google_sign_in.dart';

import '../../../../firebase_options.dart';

/// Handles Google Sign-In via Firebase Authentication across Web, Mobile, and macOS.
/// Follows google_sign_in 7.2+ platform initialization rules.
class FirebaseGoogleAuthService {
  static const String _webServerClientId =
      '293465422065-idjjemttqpnncmk17flqv95ko3buv5tb.apps.googleusercontent.com';

  bool _googleInitialized = false;

  Future<void> _ensureInitialized() async {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
    }
    if (!kIsWeb && !_googleInitialized) {
      await GoogleSignIn.instance.initialize(
        serverClientId: _webServerClientId,
      );
      _googleInitialized = true;
    }
  }

  /// Signs in with Google via Firebase Auth and returns the Firebase ID token (JWT).
  Future<String> signInAndGetIdToken() async {
    await _ensureInitialized();
    final auth = FirebaseAuth.instance;
    UserCredential credential;

    if (kIsWeb) {
      credential = await auth.signInWithPopup(GoogleAuthProvider());
    } else {
      final googleUser = await GoogleSignIn.instance.authenticate();
      final googleAuth = googleUser.authentication;
      if (googleAuth.idToken == null || googleAuth.idToken!.isEmpty) {
        throw Exception('Google Sign-In did not return an ID token.');
      }
      final oauthCred = GoogleAuthProvider.credential(idToken: googleAuth.idToken);
      credential = await auth.signInWithCredential(oauthCred);
    }

    final idToken = await credential.user?.getIdToken();
    if (idToken == null || idToken.isEmpty) {
      throw Exception('Failed to obtain Firebase ID token after Google Sign-In.');
    }
    return idToken;
  }

  Future<void> signOut() async {
    try {
      if (!kIsWeb && _googleInitialized) {
        await GoogleSignIn.instance.signOut();
      }
      if (Firebase.apps.isNotEmpty) {
        await FirebaseAuth.instance.signOut();
      }
    } catch (_) {}
  }
}

