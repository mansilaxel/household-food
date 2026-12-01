import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/error_l10n.dart';
import '../../../l10n/app_localizations.dart';
import '../../auth/domain/auth_models.dart';
import '../../auth/presentation/account_screen.dart';
import '../../planning/presentation/plan_tab.dart';
import '../../recipes/presentation/recipes_tab.dart';
import '../../shopping/presentation/shopping_tab.dart';
import 'household_controller.dart';
import 'household_onboarding_screen.dart';
import 'household_settings_screen.dart';

class MainShell extends ConsumerStatefulWidget {
  const MainShell({required this.session, super.key});

  final AuthSession session;

  @override
  ConsumerState<MainShell> createState() => _MainShellState();
}

class _MainShellState extends ConsumerState<MainShell> {
  int _selectedIndex = 0;

  @override
  Widget build(BuildContext context) {
    final householdsAsync = ref.watch(householdControllerProvider);
    final activeHousehold = ref.watch(activeHouseholdProvider);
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
              tooltip: l10n.tabSettings,
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => AccountScreen(session: widget.session),
                  ),
                );
              },
              icon: const Icon(Icons.settings_outlined),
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
          return HouseholdOnboardingScreen(session: widget.session);
        }

        final title = switch (_selectedIndex) {
          1 => l10n.tabPlan,
          2 => l10n.tabShopping,
          _ => l10n.tabRecipes,
        };

        final body = switch (_selectedIndex) {
          1 => PlanTab(
            key: ValueKey('plan-${activeHousehold.id}'),
            session: widget.session,
            household: activeHousehold,
            onGenerateShopping: (from, to) async {
              final messenger = ScaffoldMessenger.of(context);
              final applied = await showGenerateShoppingPreviewSheet(
                context,
                ref,
                householdId: activeHousehold.id,
                from: from,
                to: to,
              );
              if (applied && mounted) {
                setState(() => _selectedIndex = 2);
                messenger
                  ..hideCurrentSnackBar()
                  ..showSnackBar(
                    SnackBar(content: Text(l10n.generatedItemsAdded)),
                  );
              }
            },
          ),
          2 => ShoppingTab(
            key: ValueKey('shopping-${activeHousehold.id}'),
            session: widget.session,
            household: activeHousehold,
          ),
          _ => RecipesTab(
            key: ValueKey('recipes-${activeHousehold.id}'),
            session: widget.session,
            household: activeHousehold,
          ),
        };

        return Scaffold(
          appBar: AppBar(
            title: Text(title),
            actions: [
              IconButton(
                tooltip: l10n.householdSection,
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          HouseholdSettingsScreen(session: widget.session),
                    ),
                  );
                },
                icon: const Icon(Icons.home_outlined),
              ),
              IconButton(
                tooltip: l10n.tabSettings,
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => AccountScreen(session: widget.session),
                    ),
                  );
                },
                icon: const Icon(Icons.settings_outlined),
              ),
            ],
          ),
          body: body,
          bottomNavigationBar: NavigationBar(
            selectedIndex: _selectedIndex,
            onDestinationSelected: (index) {
              setState(() => _selectedIndex = index);
            },
            destinations: [
              NavigationDestination(
                icon: const Icon(Icons.menu_book_outlined),
                selectedIcon: const Icon(Icons.menu_book),
                label: l10n.tabRecipes,
              ),
              NavigationDestination(
                icon: const Icon(Icons.calendar_today_outlined),
                selectedIcon: const Icon(Icons.calendar_today),
                label: l10n.tabPlan,
              ),
              NavigationDestination(
                icon: const Icon(Icons.shopping_cart_outlined),
                selectedIcon: const Icon(Icons.shopping_cart),
                label: l10n.tabShopping,
              ),
            ],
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
