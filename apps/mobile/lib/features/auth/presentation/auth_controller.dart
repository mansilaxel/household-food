import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_exception.dart';
import '../data/auth_repository.dart';
import '../domain/auth_models.dart';

final authControllerProvider =
    AsyncNotifierProvider<AuthController, AuthSession?>(AuthController.new);

class AuthController extends AsyncNotifier<AuthSession?> {
  Future<AuthSession?>? _refreshInFlight;

  @override
  Future<AuthSession?> build() {
    return ref.read(authRepositoryProvider).restore();
  }

  Future<void> login({required String email, required String password}) async {
    final session = await ref
        .read(authRepositoryProvider)
        .login(email: email.trim(), password: password);
    state = AsyncData(session);
  }

  Future<void> register({
    required String email,
    required String displayName,
    required String password,
  }) async {
    final session = await ref
        .read(authRepositoryProvider)
        .register(
          email: email.trim(),
          displayName: displayName.trim(),
          password: password,
        );
    state = AsyncData(session);
  }

  Future<AuthSession?> refreshSession() {
    final existing = _refreshInFlight;
    if (existing != null) {
      return existing;
    }

    final future = _doRefresh();
    _refreshInFlight = future;
    future.whenComplete(() {
      if (identical(_refreshInFlight, future)) {
        _refreshInFlight = null;
      }
    });
    return future;
  }

  Future<AuthSession?> _doRefresh() async {
    final current = state.value;
    if (current == null) {
      return null;
    }

    try {
      final refreshed = await ref.read(authRepositoryProvider).refresh(current);
      state = AsyncData(refreshed);
      return refreshed;
    } on ApiException catch (error) {
      if (error.isUnauthorized) {
        await ref.read(authRepositoryProvider).logout(current);
        state = const AsyncData(null);
        return null;
      }
      rethrow;
    }
  }

  Future<T> runAuthenticated<T>(
    Future<T> Function(String accessToken) action,
  ) async {
    final current = state.value;
    if (current == null) {
      throw const ApiException(
        code: 'unauthorized',
        message: 'Not signed in.',
        statusCode: 401,
      );
    }

    try {
      return await action(current.accessToken);
    } on ApiException catch (error) {
      if (!error.isUnauthorized) {
        rethrow;
      }
      final refreshed = await refreshSession();
      if (refreshed == null) {
        rethrow;
      }
      return action(refreshed.accessToken);
    }
  }

  Future<void> logout() async {
    final session = state.value;
    if (session == null) {
      return;
    }

    await ref.read(authRepositoryProvider).logout(session);
    state = const AsyncData(null);
  }
}
