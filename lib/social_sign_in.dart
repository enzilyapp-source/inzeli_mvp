import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';
import 'package:crypto/crypto.dart';
import 'api_auth.dart';

class SocialCredential {
  SocialCredential(this.provider, this.challengeId, this.idToken,
      {this.authorizationCode, this.displayName});
  final String provider, challengeId, idToken;
  final String? authorizationCode, displayName;
  Future<ApiResponse<Map<String, dynamic>>> submit(
          {String? username,
          String? name,
          bool consent = false,
          String? linkToken}) =>
      socialSignIn(
          provider: provider,
          challengeId: challengeId,
          idToken: idToken,
          authorizationCode: authorizationCode,
          username: username,
          displayName: name ?? displayName,
          acceptPhoneDeadline: consent,
          linkToken: linkToken);
}

class NativeSocialSignIn {
  static const enabled = bool.fromEnvironment('SOCIAL_AUTH_ENABLED');
  static const googleServerId =
      String.fromEnvironment('GOOGLE_SERVER_CLIENT_ID');
  static const googleIosId = String.fromEnvironment('GOOGLE_IOS_CLIENT_ID');
  static const appleServiceId = String.fromEnvironment('APPLE_SERVICE_ID');
  static const appleRedirect = String.fromEnvironment('APPLE_REDIRECT_URI');
  static const appleIosEnabled = bool.fromEnvironment('APPLE_SIGN_IN_ENABLED');
  static Future<void>? _googleInitialization;
  static bool get googleAvailable =>
      enabled &&
      !kIsWeb &&
      googleServerId.isNotEmpty &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS &&
              googleIosId.isNotEmpty);
  static bool get appleAvailable =>
      enabled &&
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.iOS && appleIosEnabled ||
          defaultTargetPlatform == TargetPlatform.android &&
              appleServiceId.isNotEmpty &&
              appleRedirect.startsWith('https://'));
  static Future<SocialCredential> authenticate(String provider) async {
    if (provider == 'google' && !googleAvailable ||
        provider == 'apple' && !appleAvailable) {
      throw StateError('SOCIAL_CONFIG_MISSING');
    }
    final challenge = await requestSocialChallenge(provider);
    if (!challenge.ok || challenge.data == null) {
      throw StateError(challenge.message);
    }
    final id = challenge.data!['challengeId'] as String;
    if (provider == 'google') {
      _googleInitialization ??= GoogleSignIn.instance.initialize(
          clientId:
              defaultTargetPlatform == TargetPlatform.iOS ? googleIosId : null,
          serverClientId: googleServerId);
      await _googleInitialization;
      final account = await GoogleSignIn.instance.authenticate();
      final token = account.authentication.idToken;
      if (token == null) throw StateError('SOCIAL_TOKEN_MISSING');
      return SocialCredential(provider, id, token,
          displayName: account.displayName);
    }
    final nonce = challenge.data!['nonce'] as String;
    final credential = await SignInWithApple.getAppleIDCredential(
        scopes: [
          AppleIDAuthorizationScopes.email,
          AppleIDAuthorizationScopes.fullName
        ],
        nonce: sha256.convert(utf8.encode(nonce)).toString(),
        state: id,
        webAuthenticationOptions:
            defaultTargetPlatform == TargetPlatform.android
                ? WebAuthenticationOptions(
                    clientId: appleServiceId,
                    redirectUri: Uri.parse(appleRedirect))
                : null);
    if (credential.identityToken == null) {
      throw StateError('SOCIAL_TOKEN_MISSING');
    }
    return SocialCredential(provider, id, credential.identityToken!,
        authorizationCode: credential.authorizationCode,
        displayName: [credential.givenName, credential.familyName]
            .whereType<String>()
            .join(' '));
  }

  static bool cancelled(Object e) =>
      e is SignInWithAppleAuthorizationException &&
          e.code == AuthorizationErrorCode.canceled ||
      e is GoogleSignInException &&
          e.code == GoogleSignInExceptionCode.canceled;
}
