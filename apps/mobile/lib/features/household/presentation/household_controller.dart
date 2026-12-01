import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/timezones.dart';
import '../../auth/presentation/auth_controller.dart';
import '../data/household_repository.dart';
import '../domain/household_models.dart';

final householdControllerProvider =
    AsyncNotifierProvider<HouseholdController, List<Household>>(
      HouseholdController.new,
    );

class HouseholdController extends AsyncNotifier<List<Household>> {
  @override
  Future<List<Household>> build() async {
    final session = ref.watch(authControllerProvider).value;
    if (session == null) {
      return const [];
    }

    return ref.read(householdRepositoryProvider).list(session.accessToken);
  }

  Future<Household> create(String name) async {
    final session = ref.read(authControllerProvider).value;
    if (session == null) {
      throw StateError('Not signed in');
    }

    final timezone = await ref.read(deviceTimezoneProvider.future);
    final created = await ref
        .read(householdRepositoryProvider)
        .create(session.accessToken, name, timezone: timezone);

    state = AsyncData([...(state.value ?? const []), created]);
    return created;
  }

  Future<Household> acceptInvitation(String token) async {
    final session = ref.read(authControllerProvider).value;
    if (session == null) {
      throw StateError('Not signed in');
    }

    final joined = await ref
        .read(householdRepositoryProvider)
        .acceptInvitation(session.accessToken, token);

    state = AsyncData([...(state.value ?? const []), joined]);
    return joined;
  }

  void replaceHousehold(Household updated) {
    final current = state.value;
    if (current == null) return;
    state = AsyncData([
      for (final item in current) item.id == updated.id ? updated : item,
    ]);
  }

  void removeHousehold(String householdId) {
    final current = state.value;
    if (current == null) return;
    state = AsyncData(current.where((item) => item.id != householdId).toList());
  }
}
