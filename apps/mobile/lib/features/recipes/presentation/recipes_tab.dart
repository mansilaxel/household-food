import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/error_l10n.dart';
import '../../../core/network/api_exception.dart';
import '../../../l10n/app_localizations.dart';
import '../../auth/domain/auth_models.dart';
import '../../household/domain/household_models.dart';
import '../data/recipe_repository.dart';
import '../domain/recipe_models.dart';
import 'dietary_profile_screen.dart';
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
    final token = widget.session.accessToken;
    try {
      final metadata = _metadata ?? await repo.getMetadata(token);
      final recipes = await repo.listRecipes(
        token,
        widget.household.id,
        query: _query,
        safeOnly: _safeOnly,
      );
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

  Future<void> _openDietaryProfile() async {
    final meta = _metadata;
    if (meta == null) return;
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => DietaryProfileScreen(
          session: widget.session,
          household: widget.household,
          metadata: meta,
        ),
      ),
    );
    if (changed == true) {
      await _load();
    }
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

    return Scaffold(
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Column(
              children: [
                TextField(
                  decoration: InputDecoration(
                    hintText: l10n.recipesSearchHint,
                    prefixIcon: const Icon(Icons.search),
                  ),
                  onChanged: (value) {
                    _query = value;
                    _load();
                  },
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      FilterChip(
                        selected: _safeOnly,
                        avatar: const Icon(Icons.shield_outlined, size: 18),
                        label: Text(l10n.safeForHousehold),
                        onSelected: (value) {
                          setState(() => _safeOnly = value);
                          _load();
                        },
                      ),
                      TextButton.icon(
                        onPressed: _metadata == null
                            ? null
                            : _openDietaryProfile,
                        icon: const Icon(Icons.health_and_safety_outlined),
                        label: Text(l10n.allergensAndDiet),
                      ),
                    ],
                  ),
                ),
              ],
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
                                      Text(
                                        l10n.versionBadge(recipe.versionNumber),
                                        style: theme.textTheme.labelSmall,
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
                                    ].join(' · '),
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: theme.colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                  if (recipe.hasAllergenConflict) ...[
                                    const SizedBox(height: 8),
                                    Row(
                                      children: [
                                        Icon(
                                          Icons.warning_amber_rounded,
                                          size: 16,
                                          color: theme.colorScheme.error,
                                        ),
                                        const SizedBox(width: 6),
                                        Expanded(
                                          child: Text(
                                            l10n.allergenConflictWarning(
                                              recipe.conflictingAllergens
                                                  .map(meta.allergenName)
                                                  .join(', '),
                                            ),
                                            style: TextStyle(
                                              color: theme.colorScheme.error,
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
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
