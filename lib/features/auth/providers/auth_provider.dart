import 'dart:async';
import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';

class AuthUser {
  final String id;
  final String name;
  final String email;
  final String? avatarUrl;

  const AuthUser({
    required this.id,
    required this.name,
    required this.email,
    this.avatarUrl,
  });

  factory AuthUser.fromJson(Map<String, dynamic> json) {
    final rawAvatar = json['avatar_url']?.toString().trim();
    return AuthUser(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      email: json['email']?.toString() ?? '',
      avatarUrl: rawAvatar != null && rawAvatar.isNotEmpty ? rawAvatar : null,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'email': email,
        if (avatarUrl != null && avatarUrl!.isNotEmpty) 'avatar_url': avatarUrl,
      };
}

class GoogleAuthTokens {
  final String? idToken;
  final String? accessToken;

  const GoogleAuthTokens({this.idToken, this.accessToken});

  bool get hasAnyToken =>
      (idToken != null && idToken!.trim().isNotEmpty) ||
      (accessToken != null && accessToken!.trim().isNotEmpty);
}

abstract class GoogleAuthClient {
  Future<GoogleAuthTokens?> signIn();
  Future<void> signOut();
}

class DefaultGoogleAuthClient implements GoogleAuthClient {
  static const String _envWebClientId = String.fromEnvironment('GOOGLE_WEB_CLIENT_ID');
  static const String _envServerClientId = String.fromEnvironment('GOOGLE_SERVER_CLIENT_ID');

  const DefaultGoogleAuthClient();

  GoogleSignIn _createSignIn() {
    return GoogleSignIn(
      // On Web, omit hardcoded placeholders so <meta name="google-signin-client_id">
      // in web/index.html remains the single source of truth unless overridden via --dart-define.
      clientId: kIsWeb && _envWebClientId.isNotEmpty ? _envWebClientId : null,
      serverClientId:
          !kIsWeb && _envServerClientId.isNotEmpty ? _envServerClientId : null,
      scopes: const ['email', 'profile'],
    );
  }

  @override
  Future<GoogleAuthTokens?> signIn() async {
    final googleSignIn = _createSignIn();
    final googleUser = await googleSignIn.signIn();
    if (googleUser == null) {
      return null;
    }
    final googleAuth = await googleUser.authentication;
    return GoogleAuthTokens(
      idToken: googleAuth.idToken,
      accessToken: googleAuth.accessToken,
    );
  }

  @override
  Future<void> signOut() async {
    await _createSignIn().signOut();
  }
}

final googleAuthClientProvider = Provider<GoogleAuthClient>((ref) {
  return const DefaultGoogleAuthClient();
});

class AuthState {
  final bool isInitialized;
  final bool isLoading;
  final String? token;
  final AuthUser? user;
  final String? errorMessage;

  const AuthState({
    this.isInitialized = false,
    this.isLoading = false,
    this.token,
    this.user,
    this.errorMessage,
  });

  bool get isAuthenticated => token != null && token!.isNotEmpty;

  AuthState copyWith({
    bool? isInitialized,
    bool? isLoading,
    String? token,
    AuthUser? user,
    String? errorMessage,
    bool clearSession = false,
    bool clearError = false,
  }) {
    return AuthState(
      isInitialized: isInitialized ?? this.isInitialized,
      isLoading: isLoading ?? this.isLoading,
      token: clearSession ? null : (token ?? this.token),
      user: clearSession ? null : (user ?? this.user),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class AuthNotifier extends Notifier<AuthState> {
  static const String _keyToken = 'performx_auth_token';
  static const String _keyUser = 'performx_auth_user';

  late final ApiClient _apiClient;
  late final GoogleAuthClient _googleAuthClient;
  Completer<void> _initCompleter = Completer<void>();

  @override
  AuthState build() {
    _apiClient = ref.watch(apiClientProvider);
    _googleAuthClient = ref.watch(googleAuthClientProvider);
    _apiClient.onUnauthorized = () {
      Future.microtask(() => logout());
    };
    _initCompleter = Completer<void>();
    Future.microtask(_restoreSession);
    return const AuthState();
  }

  Future<void> ensureInitialized() => _initCompleter.future;

  static bool isJwtExpired(String token, {DateTime? now}) {
    final parts = token.split('.');
    if (parts.length != 3) return true;
    try {
      final normalized = base64Url.normalize(parts[1]);
      final payloadJson = utf8.decode(base64Url.decode(normalized));
      final payload = jsonDecode(payloadJson);
      if (payload is! Map<String, dynamic>) return true;
      final exp = payload['exp'];
      if (exp is! num) return true;
      final expiry = DateTime.fromMillisecondsSinceEpoch(
        exp.toInt() * 1000,
        isUtc: true,
      );
      final currentTime = (now ?? DateTime.now()).toUtc();
      return !expiry.isAfter(currentTime);
    } catch (_) {
      return true;
    }
  }

  Future<void> _restoreSession() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString(_keyToken);
      final userJson = prefs.getString(_keyUser);

      if (token != null && token.isNotEmpty && !isJwtExpired(token)) {
        _apiClient.setAuthToken(token);
        AuthUser? user;
        if (userJson != null && userJson.isNotEmpty) {
          user = AuthUser.fromJson(jsonDecode(userJson) as Map<String, dynamic>);
        }
        state = state.copyWith(
          isInitialized: true,
          token: token,
          user: user,
          clearError: true,
        );
      } else {
        if (token != null && token.isNotEmpty) {
          await prefs.remove(_keyToken);
          await prefs.remove(_keyUser);
        }
        _apiClient.clearAuthToken();
        state = state.copyWith(isInitialized: true, clearSession: true);
      }
    } catch (_) {
      _apiClient.clearAuthToken();
      state = state.copyWith(isInitialized: true, clearSession: true);
    } finally {
      if (!_initCompleter.isCompleted) {
        _initCompleter.complete();
      }
    }
  }

  void clearError() {
    if (state.errorMessage != null) {
      state = state.copyWith(clearError: true);
    }
  }

  Future<bool> login(String email, String password) async {
    return _authenticate(
      ApiEndpoints.login,
      {'email': email.trim().toLowerCase(), 'password': password},
    );
  }

  Future<bool> signup(String name, String email, String password) async {
    return _authenticate(
      ApiEndpoints.signup,
      {
        'name': name.trim(),
        'email': email.trim().toLowerCase(),
        'password': password,
      },
    );
  }

  Future<bool> signInWithGoogle() async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final tokens = await _googleAuthClient.signIn();
      if (tokens == null) {
        return false;
      }

      if (!tokens.hasAnyToken) {
        state = state.copyWith(
          errorMessage:
              'Google authentication tokens unavailable. Please check Google OAuth setup.',
        );
        return false;
      }

      return await _authenticate(
        ApiEndpoints.googleAuth,
        {
          'id_token': (tokens.idToken ?? '').trim(),
          'access_token': (tokens.accessToken ?? '').trim(),
        },
      );
    } on PlatformException catch (e) {
      state = state.copyWith(
        errorMessage: 'Google Sign-In error: ${e.message ?? e.code}',
      );
      return false;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Google authentication exception: $e');
      }
      state = state.copyWith(
        errorMessage: kIsWeb
            ? 'Google Sign-In unavailable on Web. Please check Google OAuth Client ID & localhost configuration.'
            : 'Google Sign-In failed. Please check Google Play Services / OAuth configuration.',
      );
      return false;
    } finally {
      state = state.copyWith(isLoading: false);
    }
  }

  Future<bool> _authenticate(String endpoint, Map<String, dynamic> payload) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final response = await _apiClient.dio.post(endpoint, data: payload);
      final data = response.data;
      if (data is Map<String, dynamic> && data['token'] != null) {
        final token = data['token'].toString();
        final user = data['user'] is Map<String, dynamic>
            ? AuthUser.fromJson(data['user'] as Map<String, dynamic>)
            : null;

        _apiClient.setAuthToken(token);
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_keyToken, token);
        if (user != null) {
          await prefs.setString(_keyUser, jsonEncode(user.toJson()));
        }

        state = state.copyWith(
          isInitialized: true,
          isLoading: false,
          token: token,
          user: user,
          clearError: true,
        );
        return true;
      }

      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Unexpected authentication response',
      );
      return false;
    } on DioException catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: _extractError(e),
      );
      return false;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Authentication failed: $e',
      );
      return false;
    }
  }

  Future<void> logout() async {
    _apiClient.clearAuthToken();
    try {
      await _googleAuthClient.signOut();
    } catch (_) {
      // Ignore Google plugin sign-out errors on unsupported/uninitialized platforms
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_keyToken);
      await prefs.remove(_keyUser);
    } catch (_) {
      // Ignore storage cleanup errors on logout
    }
    state = state.copyWith(
      isInitialized: true,
      isLoading: false,
      clearSession: true,
      clearError: true,
    );
  }

  String _extractError(DioException e) {
    final data = e.response?.data;
    if (data is Map<String, dynamic> && data['error'] != null) {
      return data['error'].toString();
    }
    if (e.type == DioExceptionType.connectionTimeout ||
        e.type == DioExceptionType.receiveTimeout ||
        e.type == DioExceptionType.connectionError) {
      return 'Cannot reach PERFORMX backend at ${ApiEndpoints.baseUrl}';
    }
    return e.message ?? 'Authentication failed';
  }
}

final authProvider = NotifierProvider<AuthNotifier, AuthState>(AuthNotifier.new);
