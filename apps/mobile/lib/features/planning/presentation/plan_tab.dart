import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/error_l10n.dart';
import '../../../core/l10n/locale_provider.dart';
import '../../../core/network/api_exception.dart';
import '../../../l10n/app_localizations.dart';
import '../../auth/domain/auth_models.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../household/domain/household_models.dart';
import '../../recipes/data/recipe_repository.dart';
import '../../recipes/domain/recipe_models.dart';
import '../data/planning_repository.dart';
import '../domain/planning_models.dart';

String formatIsoDate(DateTime date) => DateFormat('yyyy-MM-dd').format(date);

DateTime mondayOfWeek(DateTime date) {
  final local = DateTime(date.year, date.month, date.day);
  return local.subtract(Duration(days: local.weekday - DateTime.monday));
}

class PlanTab extends ConsumerStatefulWidget {
  const PlanTab({
    required this.session,
    required this.household,
    this.onGenerateShopping,
    super.key,
  });

  final AuthSession session;
  final Household household;
  final void Function(String from, String to)? onGenerateShopping;

  @override
  ConsumerState<PlanTab> createState() => _PlanTabState();
}

class _PlanTabState extends ConsumerState<PlanTab> {
  late DateTime _weekStart;
  List<PlannedMeal> _meals = const [];
  List<LeftoverItem> _leftovers = const [];
  List<RecipeSummary> _recipes = const [];
  CatalogMetadata? _metadata;
  bool _loading = true;
  Object? _error;

  bool get _canEdit => widget.household.role != 'restricted';
  bool get _showLeftovers => widget.household.trackingMode != 'plan_only';

  DateTime get _weekEnd => _weekStart.add(const Duration(days: 6));

  @override
  void initState() {
    super.initState();
    _weekStart = mondayOfWeek(DateTime.now());
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final planRepo = ref.read(planningRepositoryProvider);
    final recipeRepo = ref.read(recipeRepositoryProvider);
    final auth = ref.read(authControllerProvider.notifier);

    try {
      final result = await auth.runAuthenticated((token) async {
        final plan = await planRepo.getMealPlan(
          token,
          widget.household.id,
          from: formatIsoDate(_weekStart),
          to: formatIsoDate(_weekEnd),
        );
        final leftovers = _showLeftovers
            ? await planRepo.listLeftovers(token, widget.household.id)
            : const <LeftoverItem>[];
        final meta = _metadata ?? await recipeRepo.getMetadata(token);
        final recipes = await recipeRepo.listRecipes(
          token,
          widget.household.id,
        );
        return (plan, leftovers, meta, recipes);
      });
      if (mounted) {
        setState(() {
          _meals = result.$1.meals;
          _leftovers = result.$2;
          _metadata = result.$3;
          _recipes = result.$4;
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

  void _shiftWeek(int deltaWeeks) {
    setState(() {
      _weekStart = _weekStart.add(Duration(days: deltaWeeks * 7));
    });
    _load();
  }

  Future<void> _addPlannedMeal({DateTime? initialDate}) async {
    final created = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => _AddPlannedMealSheet(
        householdId: widget.household.id,
        initialDate: initialDate ?? _weekStart,
        recipes: _recipes,
        metadata: _metadata,
      ),
    );
    if (created == true) {
      await _load();
    }
  }

  Future<void> _transitionMeal(PlannedMeal meal, String status) async {
    String? leftoverPortions;
    String? leftoverStorage;

    if (status == 'cooked' && _showLeftovers) {
      final result = await _promptLeftovers();
      if (result == null) return;
      leftoverPortions = result.$1;
      leftoverStorage = result.$2;
    }

    try {
      await ref.read(authControllerProvider.notifier).runAuthenticated((token) {
        return ref
            .read(planningRepositoryProvider)
            .updatePlannedMeal(
              token,
              widget.household.id,
              meal.id,
              status: status,
              leftoverPortions: leftoverPortions,
              leftoverStorageLocation: leftoverStorage,
            );
      });
      await _load();
    } on ApiException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(
                localizedErrorMessage(AppLocalizations.of(context), error),
              ),
            ),
          );
      }
    }
  }

  Future<(String?, String?)?> _promptLeftovers() {
    return showDialog<(String?, String?)>(
      context: context,
      builder: (_) => const _LeftoversDialog(),
    );
  }

  Future<void> _deleteMeal(PlannedMeal meal) async {
    try {
      await ref.read(authControllerProvider.notifier).runAuthenticated((token) {
        return ref
            .read(planningRepositoryProvider)
            .deletePlannedMeal(token, widget.household.id, meal.id);
      });
      await _load();
    } on ApiException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(
                localizedErrorMessage(AppLocalizations.of(context), error),
              ),
            ),
          );
      }
    }
  }

  Future<void> _updateLeftover(
    LeftoverItem item, {
    required String status,
    String? storageLocation,
  }) async {
    try {
      await ref.read(authControllerProvider.notifier).runAuthenticated((token) {
        return ref
            .read(planningRepositoryProvider)
            .updateLeftover(
              token,
              widget.household.id,
              item.id,
              status: status,
              storageLocation: storageLocation,
            );
      });
      await _load();
    } on ApiException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(
                localizedErrorMessage(AppLocalizations.of(context), error),
              ),
            ),
          );
      }
    }
  }

  String _statusLabel(AppLocalizations l10n, String status) => switch (status) {
    'cooking' => l10n.statusCooking,
    'cooked' => l10n.statusCooked,
    'skipped' => l10n.statusSkipped,
    'cancelled' => l10n.statusCancelled,
    _ => l10n.statusPlanned,
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final localeTag = Localizations.localeOf(context).toLanguageTag();

    ref.listen<String>(effectiveLanguageCodeProvider, (_, _) {
      _metadata = null;
      _load();
    });
    final rangeLabel =
        '${DateFormat.MMMd(localeTag).format(_weekStart)} – ${DateFormat.MMMd(localeTag).format(_weekEnd)}';

    final mealsByDate = <String, List<PlannedMeal>>{};
    for (final meal in _meals) {
      mealsByDate.putIfAbsent(meal.mealDate, () => []).add(meal);
    }

    return Scaffold(
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
            child: Row(
              children: [
                IconButton(
                  onPressed: () => _shiftWeek(-1),
                  icon: const Icon(Icons.chevron_left),
                ),
                Expanded(
                  child: Text(
                    rangeLabel,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () => _shiftWeek(1),
                  icon: const Icon(Icons.chevron_right),
                ),
              ],
            ),
          ),
          if (_canEdit &&
              _meals.isNotEmpty &&
              widget.onGenerateShopping != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton.tonalIcon(
                  onPressed: () => widget.onGenerateShopping!(
                    formatIsoDate(_weekStart),
                    formatIsoDate(_weekEnd),
                  ),
                  icon: const Icon(Icons.shopping_cart_checkout_outlined),
                  label: Text(l10n.generateShoppingList),
                ),
              ),
            ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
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
                    ),
                  )
                : RefreshIndicator(
                    onRefresh: _load,
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
                      children: [
                        if (_showLeftovers && _leftovers.isNotEmpty) ...[
                          Text(
                            l10n.leftoversTitle,
                            style: theme.textTheme.titleSmall?.copyWith(
                              color: theme.colorScheme.primary,
                            ),
                          ),
                          const SizedBox(height: 8),
                          for (final item in _leftovers)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: Card(
                                child: ListTile(
                                  leading: Icon(
                                    item.storageLocation == 'freezer'
                                        ? Icons.ac_unit_outlined
                                        : Icons.kitchen_outlined,
                                  ),
                                  title: Text(item.title),
                                  subtitle: Text(
                                    [
                                      l10n.portionsLabel(item.portions),
                                      if (item.useBy != null) item.useBy!,
                                    ].join(' · '),
                                  ),
                                  trailing: _canEdit
                                      ? PopupMenuButton<String>(
                                          onSelected: (action) {
                                            switch (action) {
                                              case 'eat':
                                                _updateLeftover(
                                                  item,
                                                  status: 'consumed',
                                                );
                                              case 'freeze':
                                                _updateLeftover(
                                                  item,
                                                  status: 'frozen',
                                                  storageLocation: 'freezer',
                                                );
                                              case 'discard':
                                                _updateLeftover(
                                                  item,
                                                  status: 'discarded',
                                                );
                                            }
                                          },
                                          itemBuilder: (_) => [
                                            PopupMenuItem(
                                              value: 'eat',
                                              child: Text(l10n.leftoverEat),
                                            ),
                                            if (item.storageLocation !=
                                                'freezer')
                                              PopupMenuItem(
                                                value: 'freeze',
                                                child: Text(
                                                  l10n.leftoverFreeze,
                                                ),
                                              ),
                                            PopupMenuItem(
                                              value: 'discard',
                                              child: Text(l10n.leftoverDiscard),
                                            ),
                                          ],
                                        )
                                      : null,
                                ),
                              ),
                            ),
                          const SizedBox(height: 12),
                        ],
                        if (_meals.isEmpty)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 48),
                            child: Column(
                              children: [
                                Icon(
                                  Icons.calendar_today_outlined,
                                  size: 56,
                                  color: theme.colorScheme.primary,
                                ),
                                const SizedBox(height: 14),
                                Text(
                                  l10n.noMealsPlanned,
                                  style: theme.textTheme.titleLarge,
                                  textAlign: TextAlign.center,
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  l10n.noMealsPlannedHint,
                                  textAlign: TextAlign.center,
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          )
                        else
                          for (var offset = 0; offset < 7; offset++) ...[
                            Builder(
                              builder: (context) {
                                final day = _weekStart.add(
                                  Duration(days: offset),
                                );
                                final iso = formatIsoDate(day);
                                final dayMeals = mealsByDate[iso] ?? const [];
                                if (dayMeals.isEmpty) {
                                  return const SizedBox.shrink();
                                }
                                final dayLabel = DateFormat.E(localeTag)
                                    .add_MMMd()
                                    .format(day);
                                return Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Padding(
                                      padding: const EdgeInsets.only(
                                        top: 8,
                                        bottom: 6,
                                      ),
                                      child: Text(
                                        dayLabel,
                                        style: theme.textTheme.titleSmall
                                            ?.copyWith(
                                              color: theme.colorScheme.primary,
                                              fontWeight: FontWeight.w700,
                                            ),
                                      ),
                                    ),
                                    for (final meal in dayMeals)
                                      Padding(
                                        padding: const EdgeInsets.only(
                                          bottom: 8,
                                        ),
                                        child: _PlannedMealCard(
                                          meal: meal,
                                          statusLabel: _statusLabel(
                                            l10n,
                                            meal.status,
                                          ),
                                          canEdit: _canEdit,
                                          onTransition: (s) =>
                                              _transitionMeal(meal, s),
                                          onDelete: () => _deleteMeal(meal),
                                        ),
                                      ),
                                  ],
                                );
                              },
                            ),
                          ],
                      ],
                    ),
                  ),
          ),
        ],
      ),
      floatingActionButton: _canEdit
          ? FloatingActionButton.extended(
              onPressed: () => _addPlannedMeal(initialDate: _weekStart),
              icon: const Icon(Icons.add),
              label: Text(l10n.addPlannedMeal),
            )
          : null,
    );
  }
}

class _PlannedMealCard extends StatelessWidget {
  const _PlannedMealCard({
    required this.meal,
    required this.statusLabel,
    required this.canEdit,
    required this.onTransition,
    required this.onDelete,
  });

  final PlannedMeal meal;
  final String statusLabel;
  final bool canEdit;
  final ValueChanged<String> onTransition;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);

    return Card(
      child: ListTile(
        title: Text(
          meal.title,
          style: TextStyle(
            fontWeight: FontWeight.w600,
            decoration: meal.isTerminal ? TextDecoration.lineThrough : null,
          ),
        ),
        subtitle: Text(
          [
            l10n.servingsLabel(meal.servings),
            statusLabel,
            if (meal.notes.isNotEmpty) meal.notes,
          ].join(' · '),
        ),
        leading: meal.hasAllergenConflict
            ? Icon(Icons.warning_amber_rounded, color: theme.colorScheme.error)
            : Icon(
                meal.isCooked
                    ? Icons.check_circle_outline
                    : Icons.restaurant_outlined,
                color: meal.isCooked
                    ? theme.colorScheme.primary
                    : theme.colorScheme.onSurfaceVariant,
              ),
        trailing: canEdit && !meal.isCooked && !meal.isTerminal
            ? PopupMenuButton<String>(
                onSelected: (action) {
                  if (action == 'delete') {
                    onDelete();
                  } else {
                    onTransition(action);
                  }
                },
                itemBuilder: (_) => [
                  if (meal.status == 'planned')
                    PopupMenuItem(
                      value: 'cooking',
                      child: Text(l10n.startCooking),
                    ),
                  PopupMenuItem(value: 'cooked', child: Text(l10n.markCooked)),
                  if (meal.status == 'planned')
                    PopupMenuItem(value: 'skipped', child: Text(l10n.skipMeal)),
                  PopupMenuItem(
                    value: 'cancelled',
                    child: Text(l10n.cancelMeal),
                  ),
                  PopupMenuItem(value: 'delete', child: Text(l10n.deleteMeal)),
                ],
              )
            : null,
      ),
    );
  }
}

class _AddPlannedMealSheet extends ConsumerStatefulWidget {
  const _AddPlannedMealSheet({
    required this.householdId,
    required this.initialDate,
    required this.recipes,
    required this.metadata,
  });

  final String householdId;
  final DateTime initialDate;
  final List<RecipeSummary> recipes;
  final CatalogMetadata? metadata;

  @override
  ConsumerState<_AddPlannedMealSheet> createState() =>
      _AddPlannedMealSheetState();
}

class _AddPlannedMealSheetState extends ConsumerState<_AddPlannedMealSheet> {
  final _titleController = TextEditingController();
  final _servingsController = TextEditingController(text: '2');
  final _notesController = TextEditingController();
  late DateTime _date;
  String? _selectedRecipeId;
  String? _mealFamilyCode;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _date = widget.initialDate;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _servingsController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final title = _titleController.text.trim();
    if (_selectedRecipeId == null && title.isEmpty) {
      setState(() => _error = 'Select a recipe or enter a meal name.');
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref.read(authControllerProvider.notifier).runAuthenticated((token) {
        return ref
            .read(planningRepositoryProvider)
            .createPlannedMeal(
              token,
              widget.householdId,
              mealDate: formatIsoDate(_date),
              mealFamilyCode: _mealFamilyCode,
              recipeId: _selectedRecipeId,
              title: title.isEmpty ? null : title,
              servings: int.tryParse(_servingsController.text.trim()) ?? 2,
              notes: _notesController.text.trim(),
            );
      });
      if (mounted) {
        Navigator.of(context).pop(true);
      }
    } on ApiException catch (error) {
      if (mounted) {
        setState(() {
          _error = localizedErrorMessage(AppLocalizations.of(context), error);
          _saving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, bottomInset + 20),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.addPlannedMeal,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 14),
            if (widget.recipes.isNotEmpty) ...[
              DropdownButtonFormField<String?>(
                initialValue: _selectedRecipeId,
                isExpanded: true,
                decoration: InputDecoration(labelText: l10n.pickRecipeOptional),
                items: [
                  const DropdownMenuItem<String?>(
                    value: null,
                    child: Text('—'),
                  ),
                  for (final recipe in widget.recipes)
                    DropdownMenuItem<String?>(
                      value: recipe.id,
                      child: Text(recipe.title),
                    ),
                ],
                onChanged: (value) {
                  setState(() {
                    _selectedRecipeId = value;
                    if (value != null) {
                      final r = widget.recipes.firstWhere((e) => e.id == value);
                      _servingsController.text = r.servings.toString();
                    }
                  });
                },
              ),
              const SizedBox(height: 12),
            ],
            TextField(
              controller: _titleController,
              decoration: InputDecoration(labelText: l10n.adHocMealTitle),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: InkWell(
                    onTap: () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: _date,
                        firstDate: DateTime(2020),
                        lastDate: DateTime(2100),
                      );
                      if (picked != null) {
                        setState(() => _date = picked);
                      }
                    },
                    child: InputDecorator(
                      decoration: InputDecoration(labelText: l10n.mealDate),
                      child: Text(formatIsoDate(_date)),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                SizedBox(
                  width: 100,
                  child: TextField(
                    controller: _servingsController,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(labelText: l10n.servings),
                  ),
                ),
              ],
            ),
            if (widget.metadata != null &&
                widget.metadata!.mealFamilies.isNotEmpty) ...[
              const SizedBox(height: 12),
              DropdownButtonFormField<String?>(
                initialValue: _mealFamilyCode,
                isExpanded: true,
                decoration: InputDecoration(labelText: l10n.mealFamily),
                items: [
                  const DropdownMenuItem<String?>(
                    value: null,
                    child: Text('—'),
                  ),
                  for (final mf in widget.metadata!.mealFamilies)
                    DropdownMenuItem<String?>(
                      value: mf.code,
                      child: Text(mf.name),
                    ),
                ],
                onChanged: (value) => setState(() => _mealFamilyCode = value),
              ),
            ],
            const SizedBox(height: 12),
            TextField(
              controller: _notesController,
              decoration: InputDecoration(labelText: l10n.notesOptional),
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
            ],
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _saving ? null : _submit,
              child: Text(_saving ? l10n.saving : l10n.save),
            ),
          ],
        ),
      ),
    );
  }
}

class _LeftoversDialog extends StatefulWidget {
  const _LeftoversDialog();

  @override
  State<_LeftoversDialog> createState() => _LeftoversDialogState();
}

class _LeftoversDialogState extends State<_LeftoversDialog> {
  final _controller = TextEditingController();
  String _storage = 'fridge';

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l10n.markCooked),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l10n.saveLeftoversPrompt),
          const SizedBox(height: 12),
          TextField(
            controller: _controller,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: l10n.leftoverPortionsOptional,
              hintText: '2',
            ),
          ),
          const SizedBox(height: 12),
          SegmentedButton<String>(
            segments: [
              ButtonSegment(value: 'fridge', label: Text(l10n.storageFridge)),
              ButtonSegment(value: 'freezer', label: Text(l10n.storageFreezer)),
            ],
            selected: {_storage},
            onSelectionChanged: (sel) => setState(() => _storage = sel.first),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(null),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: () {
            final raw = _controller.text.trim().replaceAll(',', '.');
            final parsed = double.tryParse(raw);
            if (parsed != null && parsed > 0) {
              Navigator.of(context).pop((raw, _storage));
            } else {
              Navigator.of(context).pop((null, null));
            }
          },
          child: Text(l10n.markCooked),
        ),
      ],
    );
  }
}
