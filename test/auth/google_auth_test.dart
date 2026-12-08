import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:performax/core/network/api_client.dart';
import 'package:performax/core/network/api_endpoints.dart';
import 'package:performax/core/theme/app_theme.dart';
import 'package:performax/features/auth/providers/auth_provider.dart';
import 'package:performax/features/auth/screens/auth_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _StubAdapter implements HttpClientAdapter {
  final Future<ResponseBody> Function(RequestOptions options) handler;
  final List<RequestOptions> recordedRequests = [];

  _StubAdapter(this.handler);

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    recordedRequests.add(options);
    return handler(options);
  }

  @override
  void close({bool force = false}) {}
}

class _FakeGoogleAuthClient implements GoogleAuthClient {
  GoogleAuthTokens? tokensToReturn;
  Object? errorToThrow;
  int signInCalls = 0;
  int signOutCalls = 0;

  _FakeGoogleAuthClient({this.tokensToReturn});

  @override
  Future<GoogleAuthTokens?> signIn() async {
    signInCalls++;
    if (errorToThrow != null) {
      throw errorToThrow!;
    }
    return tokensToReturn;
  }

  @override
  Future<void> signOut() async {
    signOutCalls++;
  }
}

String _makeJwt({required int expSeconds}) {
  final header = base64Url.encode(utf8.encode(jsonEncode({
    'alg': 'HS256',
    'typ': 'JWT',
  })));
  final payload = base64Url.encode(utf8.encode(jsonEncode({
    'user_id': 42,
    'exp': expSeconds,
  })));
  return '$header.$payload.signature';
}

ResponseBody _jsonResponse(int statusCode, Map<String, dynamic> body) {
  return ResponseBody.fromString(
    jsonEncode(body),
    statusCode,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Email & Google Auth Unit Tests', () {
    test('AuthUser model handles Google Auth JSON and optional avatar_url', () {
      final user = AuthUser.fromJson({
        'id': '101',
        'name': 'Google Achiever',
        'email': 'google@example.com',
        'avatar_url': 'https://example.com/avatar.png',
      });

      expect(user.id, equals('101'));
      expect(user.name, equals('Google Achiever'));
      expect(user.email, equals('google@example.com'));
      expect(user.avatarUrl, equals('https://example.com/avatar.png'));
      expect(
        user.toJson()['avatar_url'],
        equals('https://example.com/avatar.png'),
      );
    });

    test('AuthNotifier.isJwtExpired detects valid, expired, and malformed tokens',
        () {
      final now = DateTime.utc(2026, 12, 8, 12, 0, 0);
      final futureExp =
          now.add(const Duration(hours: 1)).millisecondsSinceEpoch ~/ 1000;
      final pastExp =
          now.subtract(const Duration(seconds: 5)).millisecondsSinceEpoch ~/
              1000;

      expect(
        AuthNotifier.isJwtExpired(_makeJwt(expSeconds: futureExp), now: now),
        isFalse,
      );
      expect(
        AuthNotifier.isJwtExpired(_makeJwt(expSeconds: pastExp), now: now),
        isTrue,
      );
      expect(AuthNotifier.isJwtExpired('not-a-jwt', now: now), isTrue);
    });

    test('Email login and signup normalize email and persist session', () async {
      final futureExp =
          DateTime.now().toUtc().add(const Duration(hours: 24)).millisecondsSinceEpoch ~/
              1000;
      final validJwt = _makeJwt(expSeconds: futureExp);

      final apiClient = ApiClient();
      final adapter = _StubAdapter((options) async {
        final data = options.data as Map<String, dynamic>;
        if (options.path == ApiEndpoints.login) {
          expect(data['email'], equals('alex@example.com'));
          return _jsonResponse(200, {
            'token': validJwt,
            'user': {
              'id': 7,
              'name': 'Alex Dev',
              'email': 'alex@example.com',
            },
          });
        }
        if (options.path == ApiEndpoints.signup) {
          return _jsonResponse(409, {
            'error': 'User with this email already exists',
          });
        }
        return _jsonResponse(404, {'error': 'Not found'});
      });
      apiClient.dio.httpClientAdapter = adapter;

      final container = ProviderContainer(
        overrides: [
          apiClientProvider.overrideWithValue(apiClient),
          googleAuthClientProvider.overrideWithValue(_FakeGoogleAuthClient()),
        ],
      );
      addTearDown(container.dispose);

      final notifier = container.read(authProvider.notifier);
      await notifier.ensureInitialized();

      final loginOk = await notifier.login('  ALEX@Example.COM ', 'StrongPass123');
      expect(loginOk, isTrue);

      final stateAfterLogin = container.read(authProvider);
      expect(stateAfterLogin.isAuthenticated, isTrue);
      expect(stateAfterLogin.token, equals(validJwt));
      expect(stateAfterLogin.user?.email, equals('alex@example.com'));
      expect(apiClient.hasAuthToken, isTrue);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('performx_auth_token'), equals(validJwt));

      final dupSignupOk =
          await notifier.signup('Alex', 'alex@example.com', 'StrongPass123');
      expect(dupSignupOk, isFalse);
      expect(
        container.read(authProvider).errorMessage,
        equals('User with this email already exists'),
      );
    });

    test('Google Sign-In authenticates via backend and logout cleans up Google session',
        () async {
      final futureExp =
          DateTime.now().toUtc().add(const Duration(hours: 24)).millisecondsSinceEpoch ~/
              1000;
      final validJwt = _makeJwt(expSeconds: futureExp);

      final fakeGoogle = _FakeGoogleAuthClient(
        tokensToReturn: const GoogleAuthTokens(
          idToken: 'google-id-tok',
          accessToken: 'google-access-tok',
        ),
      );

      final apiClient = ApiClient();
      final adapter = _StubAdapter((options) async {
        expect(options.path, equals(ApiEndpoints.googleAuth));
        final data = options.data as Map<String, dynamic>;
        expect(data['id_token'], equals('google-id-tok'));
        expect(data['access_token'], equals('google-access-tok'));
        return _jsonResponse(200, {
          'token': validJwt,
          'user': {
            'id': 12,
            'name': 'Google Achiever',
            'email': 'achiever@gmail.com',
            'avatar_url': 'https://example.com/pic.png',
          },
        });
      });
      apiClient.dio.httpClientAdapter = adapter;

      final container = ProviderContainer(
        overrides: [
          apiClientProvider.overrideWithValue(apiClient),
          googleAuthClientProvider.overrideWithValue(fakeGoogle),
        ],
      );
      addTearDown(container.dispose);

      final notifier = container.read(authProvider.notifier);
      await notifier.ensureInitialized();

      final ok = await notifier.signInWithGoogle();
      expect(ok, isTrue);
      expect(fakeGoogle.signInCalls, equals(1));
      final authState = container.read(authProvider);
      expect(authState.isAuthenticated, isTrue);
      expect(authState.user?.avatarUrl, equals('https://example.com/pic.png'));

      await notifier.logout();
      expect(fakeGoogle.signOutCalls, equals(1));
      expect(apiClient.hasAuthToken, isFalse);
      expect(container.read(authProvider).isAuthenticated, isFalse);
    });

    test('Google Sign-In handles cancellation and missing tokens without calling backend',
        () async {
      final fakeGoogle = _FakeGoogleAuthClient(tokensToReturn: null);
      final apiClient = ApiClient();
      final adapter = _StubAdapter((options) async {
        return _jsonResponse(500, {'error': 'Should not be called'});
      });
      apiClient.dio.httpClientAdapter = adapter;

      final container = ProviderContainer(
        overrides: [
          apiClientProvider.overrideWithValue(apiClient),
          googleAuthClientProvider.overrideWithValue(fakeGoogle),
        ],
      );
      addTearDown(container.dispose);

      final notifier = container.read(authProvider.notifier);
      await notifier.ensureInitialized();

      // Cancelled by user
      final cancelled = await notifier.signInWithGoogle();
      expect(cancelled, isFalse);
      expect(container.read(authProvider).errorMessage, isNull);
      expect(container.read(authProvider).isLoading, isFalse);
      expect(adapter.recordedRequests, isEmpty);

      // Google returned empty tokens
      fakeGoogle.tokensToReturn = const GoogleAuthTokens(idToken: '', accessToken: '');
      final missingTokens = await notifier.signInWithGoogle();
      expect(missingTokens, isFalse);
      expect(container.read(authProvider).errorMessage, isNotNull);
      expect(adapter.recordedRequests, isEmpty);
    });

    test('Session restore purges expired JWT and retains valid JWT', () async {
      final pastExp =
          DateTime.now().toUtc().subtract(const Duration(minutes: 10)).millisecondsSinceEpoch ~/
              1000;
      SharedPreferences.setMockInitialValues({
        'performx_auth_token': _makeJwt(expSeconds: pastExp),
        'performx_auth_user': jsonEncode({
          'id': '1',
          'name': 'Expired User',
          'email': 'expired@example.com',
        }),
      });

      final apiClient = ApiClient();
      final container1 = ProviderContainer(
        overrides: [
          apiClientProvider.overrideWithValue(apiClient),
          googleAuthClientProvider.overrideWithValue(_FakeGoogleAuthClient()),
        ],
      );
      await container1.read(authProvider.notifier).ensureInitialized();
      expect(container1.read(authProvider).isAuthenticated, isFalse);
      expect(apiClient.hasAuthToken, isFalse);
      container1.dispose();

      final futureExp =
          DateTime.now().toUtc().add(const Duration(hours: 2)).millisecondsSinceEpoch ~/
              1000;
      final freshJwt = _makeJwt(expSeconds: futureExp);
      SharedPreferences.setMockInitialValues({
        'performx_auth_token': freshJwt,
        'performx_auth_user': jsonEncode({
          'id': '2',
          'name': 'Active User',
          'email': 'active@example.com',
        }),
      });

      final container2 = ProviderContainer(
        overrides: [
          apiClientProvider.overrideWithValue(apiClient),
          googleAuthClientProvider.overrideWithValue(_FakeGoogleAuthClient()),
        ],
      );
      addTearDown(container2.dispose);
      await container2.read(authProvider.notifier).ensureInitialized();
      expect(container2.read(authProvider).isAuthenticated, isTrue);
      expect(container2.read(authProvider).user?.email, equals('active@example.com'));
      expect(apiClient.hasAuthToken, isTrue);
    });
  });

  group('AuthScreen Widget Tests', () {
    testWidgets('AuthScreen renders Continue with Google button and validates email inputs',
        (WidgetTester tester) async {
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: AppTheme.darkTheme,
            home: const AuthScreen(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('Continue with Google'), findsOneWidget);
      expect(find.text('SIGN IN'), findsOneWidget);

      // Invalid email (missing domain) shows inline validation error
      await tester.enterText(find.byType(TextField).at(0), 'bad@email');
      await tester.enterText(find.byType(TextField).at(1), 'StrongPass123');
      await tester.tap(find.text('SIGN IN'));
      await tester.pump();

      expect(find.text('Please enter a valid email address'), findsOneWidget);

      // Switching to Sign Up clears local validation error and reveals Full Name
      await tester.tap(find.text('Sign Up'));
      await tester.pump();

      expect(find.text('Please enter a valid email address'), findsNothing);
      expect(find.text('CREATE ACCOUNT'), findsOneWidget);
      expect(find.byType(TextField), findsNWidgets(3));

      // Password visibility toggle exists and switches icon
      expect(find.byIcon(Icons.visibility_off_outlined), findsOneWidget);
      await tester.tap(find.byIcon(Icons.visibility_off_outlined));
      await tester.pump();
      expect(find.byIcon(Icons.visibility_outlined), findsOneWidget);
    });
  });
}
