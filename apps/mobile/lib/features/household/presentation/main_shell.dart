import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/error_l10n.dart';
import '../../../l10n/app_localizations.dart';
import '../../auth/domain/auth_models.dart';
import '../../auth/presentation/account_screen.dart';
import '../../recipes/presentation/recipes_tab.dart';
import 'household_controller.dart';
import 'household_onboarding_screen.dart';
import 'household_settings_screen.dart';
import 'household_sheets.dart';

class MainShell extends ConsumerWidget {
  const MainShell({required this.session, super.key});

  final AuthSession session;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final householdsAsync = ref.watch(householdControllerProvider);
    final activeHousehold = ref.watch(activeHouseholdProvider);
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);

    return householdsAsync.when(
      skipLoadingOnRefresh: false,
      skipLoadingOnReload: false,
      loading: () =>
          const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (error, _) => Scaffold(
        appBar: AppBar(
          title: Text(l10n.appName),
          actions: [
            IconButton(
              tooltip: l10n.accountAndSecurity,
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => AccountScreen(session: session),
                  ),
                );
              },
              icon: const Icon(Icons.manage_accounts_outlined),
            ),
          ],
        ),
        body: _MainErrorState(
          error: error,
          onRetry: () => ref.invalidate(householdControllerProvider),
        ),
      ),
      data: (households) {
        if (households.isEmpty || activeHousehold == null) {
          return HouseholdOnboardingScreen(session: session);
        }

        final hasMultiple = households.length > 1;

        return Scaffold(
          appBar: AppBar(
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l10n.tabRecipes),
                if (hasMultiple)
                  InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () => showSwitchHouseholdSheet(context, ref),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          activeHousehold.name,
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: theme.colorScheme.primary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Icon(
                          Icons.keyboard_arrow_down,
                          size: 16,
                          color: theme.colorScheme.primary,
                        ),
                      ],
                    ),
                  )
                else
                  Text(
                    activeHousehold.name,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
            actions: [
              IconButton(
                tooltip: l10n.householdAndSettings,
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => HouseholdSettingsScreen(session: session),
                    ),
                  );
                },
                icon: const Icon(Icons.settings_outlined),
              ),
            ],
          ),
          body: RecipesTab(
            key: ValueKey(activeHousehold.id),
            session: session,
            household: activeHousehold,
          ),
        );
      },
    );
  }
}

class _MainErrorState extends StatelessWidget {
  const _MainErrorState({required this.error, required this.onRetry});

  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final message = localizedErrorMessage(
      l10n,
      error,
      fallback: l10n.errorLoadHousehold,
    );
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.cloud_off_outlined, size: 48),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton.tonalIcon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: Text(l10n.retry),
            ),
          ],
        ),
      ),
    );
  }
}
