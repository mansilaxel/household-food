import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/network/api_exception.dart';
import '../../../l10n/app_localizations.dart';
import '../../auth/domain/auth_models.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../household/domain/household_models.dart';
import '../../planning/data/planning_repository.dart';
import '../../planning/presentation/plan_tab.dart';
import '../data/recipe_repository.dart';
import '../domain/recipe_models.dart';
import 'recipe_editor_screen.dart';

class RecipeDetailScreen extends ConsumerStatefulWidget {
  const RecipeDetailScreen({
    required this.session,
    required this.household,
    required this.metadata,
    required this.recipeId,
    super.key,
  });

  final AuthSession session;
  final Household household;
  final CatalogMetadata metadata;
  final String recipeId;

  @override
  ConsumerState<RecipeDetailScreen> createState() => _RecipeDetailScreenState();
}

class _RecipeDetailScreenState extends ConsumerState<RecipeDetailScreen> {
  RecipeDetail? _recipe;
  bool _loading = true;
  String? _error;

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
    try {
      final detail = await ref
          .read(recipeRepositoryProvider)
          .getRecipe(
            widget.session.accessToken,
            widget.household.id,
            widget.recipeId,
          );
      if (mounted) {
        setState(() {
          _recipe = detail;
          _loading = false;
        });
      }
    } on ApiException catch (error) {
      if (mounted) {
        setState(() {
          _error = error.message;
          _loading = false;
        });
      }
    }
  }

  Future<void> _edit() async {
    final current = _recipe;
    if (current == null) return;
    final updated = await Navigator.of(context).push<RecipeDetail>(
      MaterialPageRoute(
        builder: (_) => RecipeEditorScreen(
          session: widget.session,
          household: widget.household,
          metadata: widget.metadata,
          existing: current,
        ),
      ),
    );
    if (updated != null && mounted) {
      setState(() => _recipe = updated);
    }
  }

  Future<void> _archive() async {
    final l10n = AppLocalizations.of(context);
    try {
      await ref
          .read(recipeRepositoryProvider)
          .archiveRecipe(
            widget.session.accessToken,
            widget.household.id,
            widget.recipeId,
          );
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(l10n.recipeArchived)));
        Navigator.of(context).pop(true);
      }
    } on ApiException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(error.message)));
      }
    }
  }

  Future<void> _planRecipe(RecipeDetail recipe) async {
    final l10n = AppLocalizations.of(context);
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (picked == null || !mounted) return;
    try {
      await ref.read(authControllerProvider.notifier).runAuthenticated((token) {
        return ref
            .read(planningRepositoryProvider)
            .createPlannedMeal(
              token,
              widget.household.id,
              mealDate: formatIsoDate(picked),
              recipeId: recipe.id,
              servings: recipe.servings,
            );
      });
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(content: Text('${l10n.statusPlanned}: ${recipe.title}')),
          );
      }
    } on ApiException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(error.message)));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final recipe = _recipe;

    return Scaffold(
      appBar: AppBar(
        title: Text(recipe?.title ?? l10n.tabRecipes),
        actions: [
          if (_canEdit && recipe != null) ...[
            IconButton(
              tooltip: l10n.planThisMeal,
              onPressed: () => _planRecipe(recipe),
              icon: const Icon(Icons.event_available_outlined),
            ),
            IconButton(
              tooltip: l10n.editRecipe,
              onPressed: _edit,
              icon: const Icon(Icons.edit_outlined),
            ),
            IconButton(
              tooltip: l10n.archiveRecipe,
              onPressed: _archive,
              icon: const Icon(Icons.archive_outlined),
            ),
          ],
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null || recipe == null
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(_error ?? 'Error'),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: _load,
                    icon: const Icon(Icons.refresh),
                    label: Text(l10n.retry),
                  ),
                ],
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    Chip(label: Text(l10n.versionBadge(recipe.versionNumber))),
                    Chip(label: Text(l10n.servingsLabel(recipe.servings))),
                    if (recipe.cuisineCode != null)
                      Chip(
                        label: Text(
                          widget.metadata.cuisineName(recipe.cuisineCode)!,
                        ),
                      ),
                    if (recipe.mealFamilyCode != null)
                      Chip(
                        label: Text(
                          widget.metadata.mealFamilyName(
                            recipe.mealFamilyCode,
                          )!,
                        ),
                      ),
                  ],
                ),
                if (recipe.description.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(recipe.description, style: theme.textTheme.bodyLarge),
                ],
                if (recipe.hasAllergenConflict) ...[
                  const SizedBox(height: 14),
                  Card(
                    color: theme.colorScheme.errorContainer,
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        children: [
                          Icon(
                            Icons.warning_amber_rounded,
                            color: theme.colorScheme.onErrorContainer,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              l10n.allergenConflictWarning(
                                recipe.conflictingAllergens
                                    .map(widget.metadata.allergenName)
                                    .join(', '),
                              ),
                              style: TextStyle(
                                color: theme.colorScheme.onErrorContainer,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
                if (recipe.derivedAllergens.isNotEmpty ||
                    recipe.mayContainAllergens.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (recipe.derivedAllergens.isNotEmpty) ...[
                            Text(
                              l10n.containsAllergens,
                              style: theme.textTheme.labelLarge?.copyWith(
                                color: theme.colorScheme.error,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                for (final code in recipe.derivedAllergens)
                                  Chip(
                                    label: Text(
                                      widget.metadata.allergenName(code),
                                    ),
                                    visualDensity: VisualDensity.compact,
                                  ),
                              ],
                            ),
                          ],
                          if (recipe.mayContainAllergens.isNotEmpty) ...[
                            if (recipe.derivedAllergens.isNotEmpty)
                              const SizedBox(height: 10),
                            Text(
                              l10n.mayContainAllergens,
                              style: theme.textTheme.labelLarge,
                            ),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                for (final code in recipe.mayContainAllergens)
                                  Chip(
                                    label: Text(
                                      widget.metadata.allergenName(code),
                                    ),
                                    visualDensity: VisualDensity.compact,
                                  ),
                              ],
                            ),
                          ],
                          const SizedBox(height: 8),
                          Text(
                            l10n.allergenDisclaimer,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 20),
                Text(
                  l10n.ingredientsSection,
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                Card(
                  child: Column(
                    children: [
                      for (final ing in recipe.ingredients)
                        ListTile(
                          dense: true,
                          title: Text(ing.ingredientName),
                          subtitle: ing.preparationNote.isEmpty
                              ? null
                              : Text(ing.preparationNote),
                          trailing: Text('${ing.quantity} ${ing.unitSymbol}'),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                Text(l10n.stepsSection, style: theme.textTheme.titleMedium),
                const SizedBox(height: 8),
                for (final step in recipe.steps)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Card(
                      child: ListTile(
                        leading: CircleAvatar(
                          radius: 14,
                          child: Text('${step.stepNumber}'),
                        ),
                        title: Text(step.instruction),
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}
