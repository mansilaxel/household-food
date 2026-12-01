import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/error_l10n.dart';
import '../../../core/l10n/locale_provider.dart';
import '../../../core/network/api_exception.dart';
import '../../../l10n/app_localizations.dart';
import '../../auth/domain/auth_models.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../household/domain/household_models.dart';
import '../../household/presentation/household_controller.dart';
import '../data/recipe_repository.dart';
import '../domain/recipe_models.dart';
import 'recipe_detail_screen.dart';
import 'recipe_editor_screen.dart';

class RecipesTab extends ConsumerStatefulWidget {
  const RecipesTab({required this.session, required this.household, super.key});

  final AuthSession session;
  final Household household;

  @override
  ConsumerState<RecipesTab> createState() => _RecipesTabState();
}

class _RecipesTabState extends ConsumerState<RecipesTab> {
  CatalogMetadata? _metadata;
  List<RecipeSummary> _recipes = const [];
  bool _loading = true;
  bool _safeOnly = false;
  String _query = '';
  Object? _error;

  bool get _canEdit => widget.household.role != 'restricted';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final repo = ref.read(recipeRepositoryProvider);
    final auth = ref.read(authControllerProvider.notifier);
    try {
      final (metadata, recipes) = await auth.runAuthenticated((token) async {
        final meta = _metadata ?? await repo.getMetadata(token);
        final list = await repo.listRecipes(
          token,
          widget.household.id,
          query: _query,
          safeOnly: _safeOnly,
        );
        return (meta, list);
      });
      if (mounted) {
        setState(() {
          _metadata = metadata;
          _recipes = recipes;
          _loading = false;
        });
      }
    } on ApiException catch (error) {
      if (mounted) {
        setState(() {
          _error = error;
          _loading = false;
        });
      }
    }
  }

  Future<void> _openFilters() async {
    final l10n = AppLocalizations.of(context);
    var safeOnly = _safeOnly;

    await showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            final theme = Theme.of(context);
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      l10n.filters,
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      secondary: const Icon(Icons.shield_outlined),
                      title: Text(l10n.safeForHousehold),
                      value: safeOnly,
                      onChanged: (value) {
                        setModalState(() => safeOnly = value);
                      },
                    ),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: Text(l10n.done),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );

    if (safeOnly != _safeOnly && mounted) {
      setState(() => _safeOnly = safeOnly);
      await _load();
    }
  }

  Future<void> _showAllergenInfo(
    RecipeSummary recipe,
    CatalogMetadata meta,
  ) async {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final derivedNames = recipe.derivedAllergens
        .map(meta.allergenName)
        .toList();
    final mayContainNames = recipe.mayContainAllergens
        .map(meta.allergenName)
        .toList();
    final conflictNames = recipe.conflictingAllergens
        .map(meta.allergenName)
        .toList();

    await showDialog<void>(
      context: context,
      builder: (context) {
        return AlertDialog(
          icon: Icon(
            recipe.hasAllergenConflict
                ? Icons.warning_amber_rounded
                : Icons.verified_user_outlined,
            color: recipe.hasAllergenConflict
                ? theme.colorScheme.error
                : theme.colorScheme.primary,
          ),
          title: Text(l10n.allergenInfoTitle),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (recipe.hasAllergenConflict) ...[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.errorContainer,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    l10n.allergenConflictWarning(conflictNames.join(', ')),
                    style: TextStyle(
                      color: theme.colorScheme.onErrorContainer,
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
              ],
              if (derivedNames.isEmpty && mayContainNames.isEmpty)
                Text(l10n.noAllergensDetected)
              else ...[
                if (derivedNames.isNotEmpty) ...[
                  Text(
                    l10n.containsAllergens,
                    style: theme.textTheme.labelLarge,
                  ),
                  const SizedBox(height: 2),
                  Text(derivedNames.join(', ')),
                  const SizedBox(height: 10),
                ],
                if (mayContainNames.isNotEmpty) ...[
                  Text(
                    l10n.mayContainAllergens,
                    style: theme.textTheme.labelLarge,
                  ),
                  const SizedBox(height: 2),
                  Text(mayContainNames.join(', ')),
                  const SizedBox(height: 10),
                ],
              ],
              const SizedBox(height: 4),
              Text(
                l10n.allergenDisclaimer,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(l10n.close),
            ),
          ],
        );
      },
    );
  }

  Future<void> _createRecipe() async {
    final meta = _metadata;
    if (meta == null) return;
    final created = await Navigator.of(context).push<RecipeDetail>(
      MaterialPageRoute(
        builder: (_) => RecipeEditorScreen(
          session: widget.session,
          household: widget.household,
          metadata: meta,
        ),
      ),
    );
    if (created != null) {
      await _load();
    }
  }

  Future<void> _openRecipe(RecipeSummary recipe) async {
    final meta = _metadata;
    if (meta == null) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => RecipeDetailScreen(
          session: widget.session,
          household: widget.household,
          metadata: meta,
          recipeId: recipe.id,
        ),
      ),
    );
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);

    ref.listen<int>(recipesRefreshTickProvider, (_, _) {
      _load();
    });
    ref.listen<String>(effectiveLanguageCodeProvider, (_, _) {
      _metadata = null;
      _load();
    });

    return Scaffold(
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: TextField(
              decoration: InputDecoration(
                hintText: l10n.recipesSearchHint,
                prefixIcon: const Icon(Icons.search),
                suffixIcon: IconButton(
                  tooltip: l10n.filters,
                  onPressed: _openFilters,
                  icon: Badge(
                    isLabelVisible: _safeOnly,
                    child: Icon(
                      Icons.tune,
                      color: _safeOnly ? theme.colorScheme.primary : null,
                    ),
                  ),
                ),
              ),
              onChanged: (value) {
                _query = value;
                _load();
              },
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          localizedErrorMessage(l10n, _error!),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 12),
                        OutlinedButton.icon(
                          onPressed: _load,
                          icon: const Icon(Icons.refresh),
                          label: Text(l10n.retry),
                        ),
                      ],
                    ),
                  )
                : _recipes.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.menu_book_outlined,
                            size: 60,
                            color: theme.colorScheme.primary,
                          ),
                          const SizedBox(height: 14),
                          Text(
                            l10n.noRecipesYet,
                            style: theme.textTheme.headlineSmall,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            l10n.noRecipesHint,
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                : RefreshIndicator(
                    onRefresh: _load,
                    child: ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
                      itemCount: _recipes.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final recipe = _recipes[index];
                        final meta = _metadata!;
                        return Card(
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            onTap: () => _openRecipe(recipe),
                            child: Padding(
                              padding: const EdgeInsets.all(14),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          recipe.title,
                                          style: theme.textTheme.titleMedium,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      _AllergenBadge(
                                        hasConflict: recipe.hasAllergenConflict,
                                        label: recipe.hasAllergenConflict
                                            ? l10n.allergenWarningBadge
                                            : l10n.safeBadge,
                                        onTap: () =>
                                            _showAllergenInfo(recipe, meta),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    [
                                      l10n.servingsLabel(recipe.servings),
                                      if (recipe.totalMinutes != null)
                                        '${recipe.totalMinutes} min',
                                      if (recipe.cuisineCode != null)
                                        meta.cuisineName(recipe.cuisineCode)!,
                                      l10n.versionBadge(recipe.versionNumber),
                                    ].join(' · '),
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: theme.colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
          ),
        ],
      ),
      floatingActionButton: _canEdit && _metadata != null
          ? FloatingActionButton.extended(
              onPressed: _createRecipe,
              icon: const Icon(Icons.add),
              label: Text(l10n.newRecipe),
            )
          : null,
    );
  }
}

class _AllergenBadge extends StatelessWidget {
  const _AllergenBadge({
    required this.hasConflict,
    required this.label,
    required this.onTap,
  });

  final bool hasConflict;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final background = hasConflict
        ? theme.colorScheme.errorContainer
        : theme.colorScheme.primaryContainer;
    final foreground = hasConflict
        ? theme.colorScheme.onErrorContainer
        : theme.colorScheme.onPrimaryContainer;

    return Material(
      color: background,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                hasConflict
                    ? Icons.warning_amber_rounded
                    : Icons.verified_user_outlined,
                size: 14,
                color: foreground,
              ),
              const SizedBox(width: 4),
              Text(
                label,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: foreground,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
