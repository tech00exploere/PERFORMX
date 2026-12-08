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

  const AuthUser({
    required this.id,
    required this.name,
    required this.email,
  });

  factory AuthUser.fromJson(Map<String, dynamic> json) {
    return AuthUser(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      email: json['email']?.toString() ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'email': email,
      };
}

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
  Completer<void> _initCompleter = Completer<void>();

  @override
  AuthState build() {
    _apiClient = ref.watch(apiClientProvider);
    _apiClient.onUnauthorized = () {
      Future.microtask(() => logout());
    };
    _initCompleter = Completer<void>();
    Future.microtask(_restoreSession);
    return const AuthState();
  }

  Future<void> ensureInitialized() => _initCompleter.future;

  Future<void> _restoreSession() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString(_keyToken);
      final userJson = prefs.getString(_keyUser);

      if (token != null && token.isNotEmpty) {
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
        state = state.copyWith(isInitialized: true, clearSession: true);
      }
    } catch (_) {
      state = state.copyWith(isInitialized: true, clearSession: true);
    } finally {
      if (!_initCompleter.isCompleted) {
        _initCompleter.complete();
      }
    }
  }

  Future<bool> login(String email, String password) async {
    return _authenticate(
      ApiEndpoints.login,
      {'email': email.trim(), 'password': password},
    );
  }

  Future<bool> signup(String name, String email, String password) async {
    return _authenticate(
      ApiEndpoints.signup,
      {'name': name.trim(), 'email': email.trim(), 'password': password},
    );
  }

  Future<bool> signInWithGoogle() async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final googleSignIn = GoogleSignIn(
        clientId: kIsWeb
            ? '758111098264-webclient.apps.googleusercontent.com'
            : null,
        scopes: ['email', 'profile'],
      );

      final googleUser = await googleSignIn.signIn();
      if (googleUser == null) {
        // User cancelled sign-in
        return false;
      }

      final googleAuth = await googleUser.authentication;
      final idToken = googleAuth.idToken;
      final accessToken = googleAuth.accessToken;

      if ((idToken == null || idToken.isEmpty) &&
          (accessToken == null || accessToken.isEmpty)) {
        state = state.copyWith(
          errorMessage:
              'Google authentication tokens unavailable. Please check Google OAuth setup.',
        );
        return false;
      }

      return await _authenticate(
        ApiEndpoints.googleAuth,
        {
          'id_token': idToken ?? '',
          'access_token': accessToken ?? '',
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
        errorMessage:
            'Google Sign-In unavailable on Web. Please check Google OAuth Client ID & localhost configuration.',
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
