import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;

import 'constants.dart';
import 'user_storage.dart';

class AuthException implements Exception {
  const AuthException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Handles Google Sign-In and session exchange with the Sonix Node.js backend.
class AuthService {
  AuthService._internal();
  static final AuthService instance = AuthService._internal();

  bool _initialized = false;

  Uri _endpoint(String path) {
    final base = AppConstants.authApiBaseUrl.replaceAll(RegExp(r'/+$'), '');
    return Uri.parse('$base$path');
  }

  Future<void> _ensureInitialized() async {
    if (_initialized) return;
    final serverClientId = AppConstants.googleWebClientId.trim();
    if (serverClientId.isEmpty) {
      throw const AuthException(
        'Google Sign-In is not configured yet. Add GOOGLE_WEB_CLIENT_ID when running or building the app.',
      );
    }
    await GoogleSignIn.instance.initialize(serverClientId: serverClientId);
    _initialized = true;
  }

  /// Signs in with Google, verifies the ID token with the backend, persists
  /// the user profile + JWT locally, and returns the [UserProfile].
  /// Returns `null` if the user cancels the Google account picker.
  Future<UserProfile?> signInWithGoogle({required String language}) async {
    await _ensureInitialized();

    if (!GoogleSignIn.instance.supportsAuthenticate()) {
      throw const AuthException(
        'Google Sign-In is not supported on this platform yet.',
      );
    }

    GoogleSignInAccount account;
    try {
      account = await GoogleSignIn.instance.authenticate(
        scopeHint: const ['email', 'profile'],
      );
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) {
        return null;
      }
      throw AuthException(
        e.description?.trim().isNotEmpty == true
            ? e.description!.trim()
            : 'Google Sign-In failed. Please try again.',
      );
    }

    final idToken = account.authentication.idToken;
    if (idToken == null || idToken.isEmpty) {
      throw const AuthException(
        'Could not retrieve Google ID token. Verify your Web Client ID and SHA-1 setup.',
      );
    }

    http.Response response;
    try {
      response = await http
          .post(
            _endpoint('/api/auth/google'),
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode({
              'idToken': idToken,
              'language': language,
            }),
          )
          .timeout(const Duration(seconds: 15));
    } on TimeoutException {
      throw const AuthException(
        'Server timed out while signing in. Please try again.',
      );
    } on SocketException {
      throw const AuthException(
        'Cannot reach the Sonix server. Check your internet connection or server URL.',
      );
    }

    Map<String, dynamic> body = const {};
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) body = decoded;
    } catch (_) {}

    if (response.statusCode < 200 || response.statusCode >= 300) {
      final serverMessage = body['error']?.toString().trim();
      throw AuthException(
        serverMessage?.isNotEmpty == true
            ? serverMessage!
            : 'Sign-in failed (HTTP ${response.statusCode}).',
      );
    }

    final token = body['token']?.toString().trim() ?? '';
    final rawUser = body['user'];
    if (token.isEmpty || rawUser is! Map) {
      throw const AuthException('Received an invalid response from the server.');
    }

    final user = Map<String, dynamic>.from(rawUser);
    final name = (user['name']?.toString().trim().isNotEmpty == true)
        ? user['name'].toString().trim()
        : (account.displayName?.trim().isNotEmpty == true
              ? account.displayName!.trim()
              : account.email.split('@').first);
    final email = user['email']?.toString().trim() ?? account.email;
    final photoUrl =
        user['picture']?.toString().trim() ?? account.photoUrl ?? '';
    final googleId = user['googleId']?.toString().trim() ?? account.id;
    final savedLanguage =
        user['language'] == 'Hindi' ? 'Hindi' : 'English';

    await UserStorage.saveProfile(
      name: name,
      age: 0,
      language: savedLanguage,
      email: email,
      photoUrl: photoUrl,
      googleId: googleId,
      authToken: token,
    );

    return UserProfile(
      name: name,
      age: 0,
      language: savedLanguage,
      email: email,
      photoUrl: photoUrl,
      googleId: googleId,
    );
  }

  /// Persists the preferred music language locally and syncs with the backend
  /// when signed in.
  Future<void> updateLanguage(String language) async {
    await UserStorage.saveLanguage(language);
    final token = await UserStorage.getAuthToken();
    if (token == null) return;
    try {
      await http
          .patch(
            _endpoint('/api/auth/preferences'),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $token',
            },
            body: jsonEncode({'language': language}),
          )
          .timeout(const Duration(seconds: 8));
    } catch (_) {
      // Keep local preference even if the backend is temporarily offline.
    }
  }

  /// Signs out from the backend (best effort), Google SDK, and local session.
  Future<void> signOut() async {
    final token = await UserStorage.getAuthToken();
    if (token != null) {
      try {
        await http
            .post(
              _endpoint('/api/auth/logout'),
              headers: {'Authorization': 'Bearer $token'},
            )
            .timeout(const Duration(seconds: 5));
      } catch (_) {}
    }

    try {
      if (_initialized) {
        await GoogleSignIn.instance.signOut();
      }
    } catch (_) {}

    await UserStorage.signOutAccount();
  }
}
