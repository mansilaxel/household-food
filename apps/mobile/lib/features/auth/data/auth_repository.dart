import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../domain/auth_models.dart';

abstract class AuthRepository {
  Future<AuthSession?> restore();

  Future<AuthSession> register({
    required String email,
    required String displayName,
    required String password,
  });

  Future<AuthSession> login({required String email, required String password});

  Future<AuthSession> refresh(AuthSession session);

  Future<void> logout(AuthSession session);

  Future<List<String>> regenerateRecoveryCodes(String accessToken);

  Future<void> recoverPassword({
    required String email,
    required String recoveryCode,
    required String newPassword,
  });
}

class ApiAuthRepository implements AuthRepository {
  ApiAuthRepository(this._api, this._storage);

  static const _storageKey = 'household_food.auth_session';

  final ApiClient _api;
  final FlutterSecureStorage _storage;

  @override
  Future<AuthSession?> restore() async {
    final raw = await _storage.read(key: _storageKey);
    if (raw == null || raw.isEmpty) {
      return null;
    }

    try {
      final stored = AuthSession.fromStorageJson(
        jsonDecode(raw) as Map<String, dynamic>,
      );

      try {
        final body = await _api.get(
          '/api/v1/me',
          accessToken: stored.accessToken,
        );
        final session = stored.copyWith(
          user: AuthUser.fromJson(body as Map<String, dynamic>),
        );
        await _save(session);
        return session;
      } on ApiException catch (error) {
        if (!error.isUnauthorized) {
          return stored;
        }
      }

      try {
        return await refresh(stored);
      } on ApiException {
        await _storage.delete(key: _storageKey);
        return null;
      }
    } on FormatException {
      await _storage.delete(key: _storageKey);
      return null;
    }
  }

  @override
  Future<AuthSession> register({
    required String email,
    required String displayName,
    required String password,
  }) async {
    final body = await _api.post(
      '/api/v1/auth/register',
      body: {'email': email, 'display_name': displayName, 'password': password},
    );
    final session = AuthSession.fromAuthResponse(body as Map<String, dynamic>);
    await _save(session);
    return session;
  }

  @override
  Future<AuthSession> login({
    required String email,
    required String password,
  }) async {
    final body = await _api.post(
      '/api/v1/auth/login',
      body: {'email': email, 'password': password},
    );
    final session = AuthSession.fromAuthResponse(body as Map<String, dynamic>);
    await _save(session);
    return session;
  }

  @override
  Future<AuthSession> refresh(AuthSession session) async {
    final body = await _api.post(
      '/api/v1/auth/refresh',
      body: {'refresh_token': session.refreshToken},
    );
    final refreshed = AuthSession.fromAuthResponse(
      body as Map<String, dynamic>,
    );
    await _save(refreshed);
    return refreshed;
  }

  @override
  Future<void> logout(AuthSession session) async {
    try {
      await _api.post('/api/v1/auth/logout', accessToken: session.accessToken);
    } on ApiException {
      // Logging out locally must still work when the server is unreachable.
    } finally {
      await _storage.delete(key: _storageKey);
    }
  }

  @override
  Future<List<String>> regenerateRecoveryCodes(String accessToken) async {
    final body = await _api.post(
      '/api/v1/auth/recovery-codes/regenerate',
      accessToken: accessToken,
    );
    final codes = (body as Map<String, dynamic>)['codes'] as List<dynamic>;
    return codes.cast<String>();
  }

  @override
  Future<void> recoverPassword({
    required String email,
    required String recoveryCode,
    required String newPassword,
  }) async {
    await _api.post(
      '/api/v1/auth/recover',
      body: {
        'email': email,
        'recovery_code': recoveryCode,
        'new_password': newPassword,
      },
    );
  }

  Future<void> _save(AuthSession session) {
    return _storage.write(
      key: _storageKey,
      value: jsonEncode(session.toStorageJson()),
    );
  }
}

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => ApiAuthRepository(
    ref.watch(apiClientProvider),
    const FlutterSecureStorage(),
  ),
);
