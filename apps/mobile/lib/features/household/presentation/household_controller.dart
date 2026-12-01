import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../../core/config/timezones.dart';
import '../../auth/presentation/auth_controller.dart';
import '../data/household_repository.dart';
import '../domain/household_models.dart';

abstract class ActiveHouseholdStore {
  Future<String?> read();
  Future<void> write(String? householdId);
}

class SecureActiveHouseholdStore implements ActiveHouseholdStore {
  const SecureActiveHouseholdStore(this._storage);

  static const _key = 'flourish.active_household_id';
  final FlutterSecureStorage _storage;

  @override
  Future<String?> read() async {
    try {
      return await _storage.read(key: _key);
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  @override
  Future<void> write(String? householdId) async {
    try {
      if (householdId == null) {
        await _storage.delete(key: _key);
      } else {
        await _storage.write(key: _key, value: householdId);
      }
    } on MissingPluginException {
      // Ignore in widget tests without platform channel.
    } on PlatformException {
      // Ignore storage write errors.
    }
  }
}

final activeHouseholdStoreProvider = Provider<ActiveHouseholdStore>(
  (ref) => const SecureActiveHouseholdStore(FlutterSecureStorage()),
);

final activeHouseholdIdProvider =
    AsyncNotifierProvider<ActiveHouseholdIdController, String?>(
      ActiveHouseholdIdController.new,
    );

class ActiveHouseholdIdController extends AsyncNotifier<String?> {
  @override
  Future<String?> build() async {
    final session = ref.watch(authControllerProvider).value;
    if (session == null) {
      return null;
    }
    return ref.read(activeHouseholdStoreProvider).read();
  }

  Future<void> setActive(String? householdId) async {
    await ref.read(activeHouseholdStoreProvider).write(householdId);
    state = AsyncData(householdId);
  }
}

final householdControllerProvider =
    AsyncNotifierProvider<HouseholdController, List<Household>>(
      HouseholdController.new,
    );

class HouseholdController extends AsyncNotifier<List<Household>> {
  @override
  Future<List<Household>> build() async {
    final userId = ref.watch(
      authControllerProvider.select((auth) => auth.value?.user.id),
    );
    if (userId == null) {
      return const [];
    }

    return ref
        .read(authControllerProvider.notifier)
        .runAuthenticated(
          (token) => ref.read(householdRepositoryProvider).list(token),
        );
  }

  Future<Household> create(String name) async {
    final timezone = await ref.read(deviceTimezoneProvider.future);
    final created = await ref
        .read(authControllerProvider.notifier)
        .runAuthenticated(
          (token) => ref
              .read(householdRepositoryProvider)
              .create(token, name, timezone: timezone),
        );

    state = AsyncData([...(state.value ?? const []), created]);
    await ref.read(activeHouseholdIdProvider.notifier).setActive(created.id);
    return created;
  }

  Future<Household> acceptInvitation(String token) async {
    final joined = await ref
        .read(authControllerProvider.notifier)
        .runAuthenticated(
          (accessToken) => ref
              .read(householdRepositoryProvider)
              .acceptInvitation(accessToken, token),
        );

    final existing = state.value ?? const [];
    final alreadyPresent = existing.any((h) => h.id == joined.id);
    state = AsyncData(alreadyPresent ? existing : [...existing, joined]);
    await ref.read(activeHouseholdIdProvider.notifier).setActive(joined.id);
    return joined;
  }

  void replaceHousehold(Household updated) {
    final current = state.value;
    if (current == null) return;
    state = AsyncData([
      for (final item in current) item.id == updated.id ? updated : item,
    ]);
  }

  Future<void> removeHousehold(String householdId) async {
    final current = state.value;
    if (current == null) return;
    final remaining = current.where((item) => item.id != householdId).toList();
    state = AsyncData(remaining);
    if (ref.read(activeHouseholdIdProvider).value == householdId) {
      await ref
          .read(activeHouseholdIdProvider.notifier)
          .setActive(remaining.isNotEmpty ? remaining.first.id : null);
    }
  }
}

final activeHouseholdProvider = Provider<Household?>((ref) {
  final households = ref.watch(householdControllerProvider).value;
  if (households == null || households.isEmpty) {
    return null;
  }
  final preferredId = ref.watch(activeHouseholdIdProvider).value;
  if (preferredId != null) {
    for (final household in households) {
      if (household.id == preferredId) {
        return household;
      }
    }
  }
  return households.first;
});

final recipesRefreshTickProvider =
    NotifierProvider<RecipesRefreshTickController, int>(
      RecipesRefreshTickController.new,
    );

class RecipesRefreshTickController extends Notifier<int> {
  @override
  int build() => 0;

  void bump() => state = state + 1;
}
