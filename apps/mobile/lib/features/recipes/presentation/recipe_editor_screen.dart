import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/network/api_exception.dart';
import '../../../l10n/app_localizations.dart';
import '../../auth/domain/auth_models.dart';
import '../../household/domain/household_models.dart';
import '../data/recipe_repository.dart';
import '../domain/recipe_models.dart';

class _DraftIngredient {
  _DraftIngredient({
    required this.ingredient,
    required this.quantityController,
    required this.unitCode,
  });

  final IngredientItem ingredient;
  final TextEditingController quantityController;
  String unitCode;

  void dispose() => quantityController.dispose();
}

class RecipeEditorScreen extends ConsumerStatefulWidget {
  const RecipeEditorScreen({
    required this.session,
    required this.household,
    required this.metadata,
    this.existing,
    super.key,
  });

  final AuthSession session;
  final Household household;
  final CatalogMetadata metadata;
  final RecipeDetail? existing;

  @override
  ConsumerState<RecipeEditorScreen> createState() => _RecipeEditorScreenState();
}

class _RecipeEditorScreenState extends ConsumerState<RecipeEditorScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _descController;
  late final TextEditingController _servingsController;
  late final TextEditingController _prepController;
  late final TextEditingController _cookController;

  String? _cuisineCode;
  String? _mealFamilyCode;
  final List<_DraftIngredient> _ingredients = [];
  final List<TextEditingController> _stepControllers = [];
  final Set<String> _diets = {};
  final Set<String> _mayContain = {};

  bool _saving = false;

  Set<String> get _derivedAllergens => {
    for (final draft in _ingredients) ...draft.ingredient.allergens,
  };

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _titleController = TextEditingController(text: existing?.title ?? '');
    _descController = TextEditingController(text: existing?.description ?? '');
    _servingsController = TextEditingController(
      text: (existing?.servings ?? 4).toString(),
    );
    _prepController = TextEditingController(
      text: existing?.prepMinutes?.toString() ?? '',
    );
    _cookController = TextEditingController(
      text: existing?.cookMinutes?.toString() ?? '',
    );
    _cuisineCode = existing?.cuisineCode;
    _mealFamilyCode = existing?.mealFamilyCode;

    if (existing != null) {
      _diets.addAll(existing.diets);
      _mayContain.addAll(existing.mayContainAllergens);
      for (final ing in existing.ingredients) {
        final unit = widget.metadata.units.firstWhere(
          (u) => u.code == ing.unitCode,
          orElse: () => widget.metadata.units.first,
        );
        _ingredients.add(
          _DraftIngredient(
            ingredient: IngredientItem(
              id: ing.ingredientId,
              isLocal: ing.isLocalIngredient,
              categoryCode: 'other',
              defaultUnitCode: ing.unitCode,
              defaultUnitDimension: unit.dimension,
              name: ing.ingredientName,
              allergens: ing.allergens,
            ),
            quantityController: TextEditingController(text: ing.quantity),
            unitCode: ing.unitCode,
          ),
        );
      }
      for (final step in existing.steps) {
        _stepControllers.add(TextEditingController(text: step.instruction));
      }
    }

    if (_stepControllers.isEmpty) {
      _stepControllers.add(TextEditingController());
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descController.dispose();
    _servingsController.dispose();
    _prepController.dispose();
    _cookController.dispose();
    for (final ing in _ingredients) {
      ing.dispose();
    }
    for (final c in _stepControllers) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickIngredient() async {
    final picked = await showModalBottomSheet<IngredientItem>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => _IngredientPickerSheet(
        session: widget.session,
        household: widget.household,
        metadata: widget.metadata,
      ),
    );

    if (picked != null && mounted) {
      setState(() {
        _ingredients.add(
          _DraftIngredient(
            ingredient: picked,
            quantityController: TextEditingController(text: '1'),
            unitCode: picked.defaultUnitCode,
          ),
        );
      });
    }
  }

  Future<void> _save() async {
    final l10n = AppLocalizations.of(context);
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    if (_ingredients.isEmpty) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(l10n.addIngredient)));
      return;
    }

    final steps = _stepControllers
        .map((c) => c.text.trim())
        .where((s) => s.isNotEmpty)
        .toList();
    if (steps.isEmpty) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(l10n.addStep)));
      return;
    }

    final payload = <String, dynamic>{
      'title': _titleController.text.trim(),
      'description': _descController.text.trim(),
      'servings': int.tryParse(_servingsController.text.trim()) ?? 4,
      'prep_minutes': int.tryParse(_prepController.text.trim()),
      'cook_minutes': int.tryParse(_cookController.text.trim()),
      'cuisine_code': _cuisineCode,
      'meal_family_code': _mealFamilyCode,
      'ingredients': [
        for (final line in _ingredients)
          {
            'ingredient_id': line.ingredient.id,
            'quantity': line.quantityController.text.trim().replaceAll(
              ',',
              '.',
            ),
            'unit_code': line.unitCode,
          },
      ],
      'steps': steps,
      'diets': _diets.toList(),
      'may_contain_allergens': _mayContain
          .difference(_derivedAllergens)
          .toList(),
    };

    setState(() => _saving = true);
    final repo = ref.read(recipeRepositoryProvider);
    try {
      final RecipeDetail saved;
      if (widget.existing == null) {
        saved = await repo.createRecipe(
          widget.session.accessToken,
          widget.household.id,
          payload,
        );
      } else {
        saved = await repo.updateRecipe(
          widget.session.accessToken,
          widget.household.id,
          widget.existing!.id,
          payload,
        );
      }
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(l10n.recipeSaved)));
        Navigator.of(context).pop(saved);
      }
    } on ApiException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(error.message)));
      }
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.existing == null ? l10n.newRecipe : l10n.editRecipe),
        actions: [
          TextButton(
            onPressed: _saving ? null : _save,
            child: Text(_saving ? l10n.saving : l10n.save),
          ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              controller: _titleController,
              decoration: InputDecoration(labelText: l10n.recipeTitle),
              validator: (v) =>
                  (v ?? '').trim().isEmpty ? l10n.recipeTitle : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _descController,
              maxLines: 2,
              decoration: InputDecoration(labelText: l10n.descriptionOptional),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _servingsController,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(labelText: l10n.servings),
                    validator: (v) =>
                        (int.tryParse(v ?? '') ?? 0) > 0 ? null : '1-100',
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextFormField(
                    controller: _prepController,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(labelText: l10n.prepMinutes),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextFormField(
                    controller: _cookController,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(labelText: l10n.cookMinutes),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<String?>(
                    initialValue: _cuisineCode,
                    isExpanded: true,
                    decoration: InputDecoration(labelText: l10n.cuisine),
                    items: [
                      const DropdownMenuItem<String?>(
                        value: null,
                        child: Text('-'),
                      ),
                      for (final c in widget.metadata.cuisines)
                        DropdownMenuItem<String?>(
                          value: c.code,
                          child: Text(c.name),
                        ),
                    ],
                    onChanged: (v) => setState(() => _cuisineCode = v),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: DropdownButtonFormField<String?>(
                    initialValue: _mealFamilyCode,
                    isExpanded: true,
                    decoration: InputDecoration(labelText: l10n.mealFamily),
                    items: [
                      const DropdownMenuItem<String?>(
                        value: null,
                        child: Text('-'),
                      ),
                      for (final m in widget.metadata.mealFamilies)
                        DropdownMenuItem<String?>(
                          value: m.code,
                          child: Text(m.name),
                        ),
                    ],
                    onChanged: (v) => setState(() => _mealFamilyCode = v),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  l10n.ingredientsSection,
                  style: theme.textTheme.titleMedium,
                ),
                FilledButton.tonalIcon(
                  onPressed: _pickIngredient,
                  icon: const Icon(Icons.add),
                  label: Text(l10n.addIngredient),
                ),
              ],
            ),
            const SizedBox(height: 8),
            for (var i = 0; i < _ingredients.length; i++)
              _buildIngredientRow(i, l10n),
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(l10n.stepsSection, style: theme.textTheme.titleMedium),
                FilledButton.tonalIcon(
                  onPressed: () {
                    setState(
                      () => _stepControllers.add(TextEditingController()),
                    );
                  },
                  icon: const Icon(Icons.add),
                  label: Text(l10n.addStep),
                ),
              ],
            ),
            const SizedBox(height: 8),
            for (var i = 0; i < _stepControllers.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 14, right: 8),
                      child: Text('${i + 1}.'),
                    ),
                    Expanded(
                      child: TextFormField(
                        controller: _stepControllers[i],
                        maxLines: 2,
                        decoration: InputDecoration(
                          labelText: '${l10n.stepsSection} ${i + 1}',
                        ),
                      ),
                    ),
                    if (_stepControllers.length > 1)
                      IconButton(
                        onPressed: () {
                          setState(() {
                            _stepControllers.removeAt(i).dispose();
                          });
                        },
                        icon: const Icon(Icons.delete_outline),
                      ),
                  ],
                ),
              ),
            const SizedBox(height: 16),
            Text(l10n.containsAllergens, style: theme.textTheme.titleSmall),
            const SizedBox(height: 4),
            Text(
              l10n.derivedAllergensHint,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            Builder(
              builder: (context) {
                final derived = _derivedAllergens;
                if (derived.isEmpty) {
                  return Text(
                    l10n.noDerivedAllergens,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                      fontStyle: FontStyle.italic,
                    ),
                  );
                }
                return Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final allergen in widget.metadata.allergens)
                      if (derived.contains(allergen.code))
                        Chip(
                          avatar: Icon(
                            Icons.warning_amber_rounded,
                            size: 16,
                            color: theme.colorScheme.onErrorContainer,
                          ),
                          backgroundColor: theme.colorScheme.errorContainer,
                          label: Text(
                            allergen.name,
                            style: TextStyle(
                              color: theme.colorScheme.onErrorContainer,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                  ],
                );
              },
            ),
            const SizedBox(height: 16),
            Text(l10n.mayContainAllergens, style: theme.textTheme.titleSmall),
            const SizedBox(height: 4),
            Text(
              l10n.mayContainHint,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final allergen in widget.metadata.allergens)
                  if (!_derivedAllergens.contains(allergen.code))
                    FilterChip(
                      selected: _mayContain.contains(allergen.code),
                      label: Text(allergen.name),
                      onSelected: (selected) {
                        setState(() {
                          if (selected) {
                            _mayContain.add(allergen.code);
                          } else {
                            _mayContain.remove(allergen.code);
                          }
                        });
                      },
                    ),
              ],
            ),
            const SizedBox(height: 28),
            FilledButton.icon(
              onPressed: _saving ? null : _save,
              icon: const Icon(Icons.save_outlined),
              label: Text(_saving ? l10n.saving : l10n.save),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildIngredientRow(int index, AppLocalizations l10n) {
    final draft = _ingredients[index];
    final compatibleUnits = widget.metadata.unitsForDimension(
      draft.ingredient.defaultUnitDimension,
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      draft.ingredient.name,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                  if (draft.ingredient.isLocal)
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: Chip(
                        label: Text(l10n.localBadge),
                        visualDensity: VisualDensity.compact,
                      ),
                    ),
                  IconButton(
                    onPressed: () {
                      setState(() {
                        _ingredients.removeAt(index).dispose();
                      });
                    },
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: draft.quantityController,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: InputDecoration(labelText: l10n.quantity),
                      validator: (v) {
                        final parsed = double.tryParse(
                          (v ?? '').trim().replaceAll(',', '.'),
                        );
                        return (parsed != null && parsed > 0) ? null : '> 0';
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: draft.unitCode,
                      isExpanded: true,
                      decoration: InputDecoration(labelText: l10n.unit),
                      items: [
                        for (final u in compatibleUnits)
                          DropdownMenuItem(
                            value: u.code,
                            child: Text('${u.symbol} (${u.name})'),
                          ),
                      ],
                      onChanged: (value) {
                        if (value != null) {
                          setState(() => draft.unitCode = value);
                        }
                      },
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _IngredientPickerSheet extends ConsumerStatefulWidget {
  const _IngredientPickerSheet({
    required this.session,
    required this.household,
    required this.metadata,
  });

  final AuthSession session;
  final Household household;
  final CatalogMetadata metadata;

  @override
  ConsumerState<_IngredientPickerSheet> createState() =>
      _IngredientPickerSheetState();
}

class _IngredientPickerSheetState
    extends ConsumerState<_IngredientPickerSheet> {
  List<IngredientItem> _items = const [];
  bool _loading = true;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load([String? q]) async {
    setState(() => _loading = true);
    try {
      final list = await ref
          .read(recipeRepositoryProvider)
          .listIngredients(
            widget.session.accessToken,
            widget.household.id,
            query: q ?? _query,
          );
      if (mounted) {
        setState(() {
          _items = list;
          _loading = false;
        });
      }
    } on ApiException {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _addLocalIngredient() async {
    final created = await showModalBottomSheet<IngredientItem>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => _CreateLocalIngredientSheet(
        session: widget.session,
        household: widget.household,
        metadata: widget.metadata,
        initialName: _query,
      ),
    );
    if (created != null && mounted) {
      Navigator.of(context).pop(created);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.75,
      minChildSize: 0.45,
      maxChildSize: 0.92,
      builder: (context, scrollController) {
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        l10n.pickIngredient,
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      TextButton.icon(
                        onPressed: _addLocalIngredient,
                        icon: const Icon(Icons.add),
                        label: Text(l10n.addLocalIngredient),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    decoration: InputDecoration(
                      hintText: l10n.searchIngredients,
                      prefixIcon: const Icon(Icons.search),
                    ),
                    onChanged: (value) {
                      _query = value;
                      _load(value);
                    },
                  ),
                ],
              ),
            ),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : ListView.builder(
                      controller: scrollController,
                      itemCount: _items.length,
                      itemBuilder: (context, index) {
                        final item = _items[index];
                        return ListTile(
                          title: Text(item.name),
                          subtitle: item.allergens.isEmpty
                              ? null
                              : Text(
                                  item.allergens
                                      .map(widget.metadata.allergenName)
                                      .join(', '),
                                  style: TextStyle(
                                    color: theme.colorScheme.error,
                                    fontSize: 12,
                                  ),
                                ),
                          trailing: item.isLocal
                              ? Chip(
                                  label: Text(l10n.localBadge),
                                  visualDensity: VisualDensity.compact,
                                )
                              : Text(item.defaultUnitCode),
                          onTap: () => Navigator.of(context).pop(item),
                        );
                      },
                    ),
            ),
          ],
        );
      },
    );
  }
}

class _CreateLocalIngredientSheet extends ConsumerStatefulWidget {
  const _CreateLocalIngredientSheet({
    required this.session,
    required this.household,
    required this.metadata,
    required this.initialName,
  });

  final AuthSession session;
  final Household household;
  final CatalogMetadata metadata;
  final String initialName;

  @override
  ConsumerState<_CreateLocalIngredientSheet> createState() =>
      _CreateLocalIngredientSheetState();
}

class _CreateLocalIngredientSheetState
    extends ConsumerState<_CreateLocalIngredientSheet> {
  late final TextEditingController _nameController;
  late String _categoryCode;
  late String _unitCode;
  final Set<String> _allergens = {};
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.initialName);
    _categoryCode = widget.metadata.categories.first.code;
    _unitCode = widget.metadata.units
        .firstWhere(
          (u) => u.code == 'g',
          orElse: () => widget.metadata.units.first,
        )
        .code;
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) return;

    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final created = await ref
          .read(recipeRepositoryProvider)
          .createLocalIngredient(
            widget.session.accessToken,
            widget.household.id,
            name: name,
            categoryCode: _categoryCode,
            defaultUnitCode: _unitCode,
            allergens: _allergens.toList(),
          );
      if (mounted) {
        Navigator.of(context).pop(created);
      }
    } on ApiException catch (error) {
      if (mounted) {
        setState(() => _error = error.message);
      }
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final quantityUnits = widget.metadata.units
        .where(
          (u) =>
              u.dimension == 'mass' ||
              u.dimension == 'volume' ||
              u.dimension == 'count',
        )
        .toList();

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(24, 4, 24, bottomInset + 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.addLocalIngredient,
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _nameController,
            autofocus: true,
            decoration: InputDecoration(labelText: l10n.ingredientsSection),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: _categoryCode,
            isExpanded: true,
            items: [
              for (final c in widget.metadata.categories)
                DropdownMenuItem(value: c.code, child: Text(c.name)),
            ],
            onChanged: (v) {
              if (v != null) setState(() => _categoryCode = v);
            },
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: _unitCode,
            isExpanded: true,
            decoration: InputDecoration(labelText: l10n.unit),
            items: [
              for (final u in quantityUnits)
                DropdownMenuItem(
                  value: u.code,
                  child: Text('${u.symbol} (${u.name})'),
                ),
            ],
            onChanged: (v) {
              if (v != null) setState(() => _unitCode = v);
            },
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final a in widget.metadata.allergens)
                FilterChip(
                  selected: _allergens.contains(a.code),
                  label: Text(a.name),
                  onSelected: (selected) {
                    setState(() {
                      if (selected) {
                        _allergens.add(a.code);
                      } else {
                        _allergens.remove(a.code);
                      }
                    });
                  },
                ),
            ],
          ),
          if (_error != null) ...[
            const SizedBox(height: 10),
            Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
          ],
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _saving ? null : _submit,
            child: Text(_saving ? l10n.saving : l10n.save),
          ),
        ],
      ),
    );
  }
}
