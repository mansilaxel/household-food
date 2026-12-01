import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/auth_repository.dart';
import '../domain/auth_models.dart';

final authControllerProvider =
    AsyncNotifierProvider<AuthController, AuthSession?>(AuthController.new);

class AuthController extends AsyncNotifier<AuthSession?> {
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

  Future<void> logout() async {
    final session = state.value;
    if (session == null) {
      return;
    }

    await ref.read(authRepositoryProvider).logout(session);
    state = const AsyncData(null);
  }
}
