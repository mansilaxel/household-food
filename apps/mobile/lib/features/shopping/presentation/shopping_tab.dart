import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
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
import '../data/shopping_repository.dart';
import '../domain/shopping_models.dart';

Future<bool> showGenerateShoppingPreviewSheet(
  BuildContext context,
  WidgetRef ref, {
  required String householdId,
  required String from,
  required String to,
}) async {
  final applied = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) =>
        _GeneratePreviewSheet(householdId: householdId, from: from, to: to),
  );
  return applied == true;
}

class ShoppingTab extends ConsumerStatefulWidget {
  const ShoppingTab({
    required this.session,
    required this.household,
    super.key,
  });

  final AuthSession session;
  final Household household;

  @override
  ConsumerState<ShoppingTab> createState() => _ShoppingTabState();
}

class _ShoppingTabState extends ConsumerState<ShoppingTab> {
  ShoppingListData? _list;
  CatalogMetadata? _metadata;
  bool _loading = true;
  Object? _error;

  bool get _canEdit => widget.household.role != 'restricted';
  List<TaxonomyItem> get _aisles => _metadata?.shoppingCategories ?? const [];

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
      final result = await ref
          .read(authControllerProvider.notifier)
          .runAuthenticated((token) async {
            final list = await ref
                .read(shoppingRepositoryProvider)
                .getActiveList(token, widget.household.id);
            final meta =
                _metadata ??
                await ref.read(recipeRepositoryProvider).getMetadata(token);
            return (list, meta);
          });
      if (mounted) {
        setState(() {
          _list = result.$1;
          _metadata = result.$2;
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

  Future<void> _openAddItemSheet() async {
    final added = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => _AddShoppingItemSheet(
        householdId: widget.household.id,
        metadata: _metadata,
      ),
    );
    if (added == true) {
      await _load();
    }
  }

  Future<void> _toggleChecked(ShoppingItem item) async {
    try {
      await ref.read(authControllerProvider.notifier).runAuthenticated((token) {
        return ref
            .read(shoppingRepositoryProvider)
            .setChecked(token, widget.household.id, item.id, !item.isChecked);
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

  Future<void> _changeCategory(ShoppingItem item) async {
    if (_aisles.isEmpty) return;
    final l10n = AppLocalizations.of(context);
    final selected = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) {
        final theme = Theme.of(context);
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.6,
          minChildSize: 0.35,
          maxChildSize: 0.85,
          builder: (context, controller) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                  child: Text(
                    l10n.chooseCategory,
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    controller: controller,
                    itemCount: _aisles.length,
                    itemBuilder: (context, index) {
                      final aisle = _aisles[index];
                      final isCurrent = aisle.code == item.categoryCode;
                      return ListTile(
                        title: Text(aisle.name),
                        trailing: isCurrent
                            ? Icon(
                                Icons.check,
                                color: theme.colorScheme.primary,
                              )
                            : null,
                        onTap: () => Navigator.of(context).pop(aisle.code),
                      );
                    },
                  ),
                ),
              ],
            );
          },
        );
      },
    );

    if (selected == null || selected == item.categoryCode || !mounted) return;

    try {
      await ref.read(authControllerProvider.notifier).runAuthenticated((token) {
        return ref
            .read(shoppingRepositoryProvider)
            .updateCategory(token, widget.household.id, item.id, selected);
      });
      await _load();
    } on ApiException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(content: Text(localizedErrorMessage(l10n, error))),
          );
      }
    }
  }

  Future<void> _deleteItem(ShoppingItem item) async {
    try {
      await ref.read(authControllerProvider.notifier).runAuthenticated((token) {
        return ref
            .read(shoppingRepositoryProvider)
            .deleteItem(token, widget.household.id, item.id);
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

  Future<void> _completeList() async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.completeShoppingList),
        content: Text(l10n.completeShoppingConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.completeShoppingList),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    try {
      final next = await ref
          .read(authControllerProvider.notifier)
          .runAuthenticated(
            (token) => ref
                .read(shoppingRepositoryProvider)
                .completeList(token, widget.household.id),
          );
      if (mounted) {
        setState(() => _list = next);
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(l10n.shoppingListCompleted)));
      }
    } on ApiException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(content: Text(localizedErrorMessage(l10n, error))),
          );
      }
    }
  }

  String _sourceLabel(AppLocalizations l10n, String source) => switch (source) {
    'meal_plan' => l10n.sourceMealPlan,
    'recipe' => l10n.sourceRecipe,
    _ => l10n.sourceManual,
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final items = _list?.items ?? const <ShoppingItem>[];

    ref.listen<String>(effectiveLanguageCodeProvider, (_, _) {
      _metadata = null;
      _load();
    });

    final uncheckedByCategory = <String, List<ShoppingItem>>{};
    final checked = <ShoppingItem>[];
    for (final item in items) {
      if (item.isChecked) {
        checked.add(item);
      } else {
        uncheckedByCategory.putIfAbsent(item.categoryName, () => []).add(item);
      }
    }

    return Scaffold(
      body: _loading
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
          : items.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.shopping_cart_outlined,
                      size: 60,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(height: 14),
                    Text(
                      l10n.shoppingEmptyTitle,
                      style: theme.textTheme.headlineSmall,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      l10n.shoppingEmptyHint,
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
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
                children: [
                  for (final entry in uncheckedByCategory.entries) ...[
                    Padding(
                      padding: const EdgeInsets.only(top: 8, bottom: 6),
                      child: Text(
                        entry.key,
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: theme.colorScheme.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    for (final item in entry.value)
                      _ShoppingItemTile(
                        item: item,
                        sourceLabel: _sourceLabel(l10n, item.source),
                        canEdit: _canEdit,
                        onToggle: () => _toggleChecked(item),
                        onChangeCategory: () => _changeCategory(item),
                        onDelete: () => _deleteItem(item),
                      ),
                  ],
                  if (checked.isNotEmpty) ...[
                    const Divider(height: 24),
                    for (final item in checked)
                      _ShoppingItemTile(
                        item: item,
                        sourceLabel: _sourceLabel(l10n, item.source),
                        canEdit: _canEdit,
                        onToggle: () => _toggleChecked(item),
                        onChangeCategory: () => _changeCategory(item),
                        onDelete: () => _deleteItem(item),
                      ),
                  ],
                  if (_canEdit && items.isNotEmpty) ...[
                    const SizedBox(height: 20),
                    OutlinedButton.icon(
                      onPressed: _completeList,
                      icon: const Icon(Icons.check_circle_outline),
                      label: Text(l10n.completeShoppingList),
                    ),
                  ],
                ],
              ),
            ),
      floatingActionButton: _canEdit
          ? FloatingActionButton.extended(
              onPressed: _openAddItemSheet,
              icon: const Icon(Icons.add),
              label: Text(l10n.addShoppingItem),
            )
          : null,
    );
  }
}

class _AddShoppingItemSheet extends ConsumerStatefulWidget {
  const _AddShoppingItemSheet({
    required this.householdId,
    required this.metadata,
  });

  final String householdId;
  final CatalogMetadata? metadata;

  @override
  ConsumerState<_AddShoppingItemSheet> createState() =>
      _AddShoppingItemSheetState();
}

class _AddShoppingItemSheetState extends ConsumerState<_AddShoppingItemSheet> {
  final _nameController = TextEditingController();
  final _qtyController = TextEditingController();
  final _noteController = TextEditingController();

  List<IngredientItem> _suggestions = const [];
  IngredientItem? _selectedIngredient;
  String? _unitCode;
  String? _categoryCode;
  bool _saving = false;
  String? _error;
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    _nameController.dispose();
    _qtyController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  void _onNameChanged(String value) {
    final trimmed = value.trim();
    if (_selectedIngredient != null &&
        _selectedIngredient!.name.toLowerCase() != trimmed.toLowerCase()) {
      setState(() => _selectedIngredient = null);
    }
    _debounce?.cancel();
    if (trimmed.length < 2) {
      if (_suggestions.isNotEmpty) {
        setState(() => _suggestions = const []);
      }
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 180), () async {
      try {
        final results = await ref
            .read(authControllerProvider.notifier)
            .runAuthenticated(
              (token) => ref
                  .read(recipeRepositoryProvider)
                  .listIngredients(token, widget.householdId, query: trimmed),
            );
        if (mounted && _nameController.text.trim() == trimmed) {
          setState(() => _suggestions = results.take(5).toList());
        }
      } on ApiException {
        // Ignore suggestion lookup errors; free-text add still works.
      }
    });
  }

  void _pickSuggestion(IngredientItem ingredient) {
    setState(() {
      _selectedIngredient = ingredient;
      _nameController.text = ingredient.name;
      _nameController.selection = TextSelection.collapsed(
        offset: ingredient.name.length,
      );
      _unitCode ??= ingredient.defaultUnitCode;
      _suggestions = const [];
    });
  }

  Future<void> _submit() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'This field cannot be empty.');
      return;
    }

    final rawQty = _qtyController.text.trim().replaceAll(',', '.');
    String? qty;
    if (rawQty.isNotEmpty) {
      final parsed = double.tryParse(rawQty);
      if (parsed == null || parsed <= 0) {
        setState(() => _error = 'Quantity must be greater than zero.');
        return;
      }
      qty = rawQty;
    }

    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref.read(authControllerProvider.notifier).runAuthenticated((token) {
        return ref
            .read(shoppingRepositoryProvider)
            .addItem(
              token,
              widget.householdId,
              ingredientId: _selectedIngredient?.id,
              displayName: _selectedIngredient == null ? name : null,
              categoryCode: _categoryCode,
              quantity: qty,
              unitCode: qty != null ? _unitCode : null,
              note: _noteController.text.trim(),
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
    final aisles = widget.metadata?.shoppingCategories ?? const [];
    final units = widget.metadata?.units ?? const [];

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, bottomInset + 20),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.addShoppingItem,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _nameController,
              autofocus: true,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.done,
              onChanged: _onNameChanged,
              onSubmitted: (_) => _submit(),
              decoration: InputDecoration(
                labelText: l10n.addShoppingItemHint,
                prefixIcon: const Icon(Icons.add_shopping_cart),
              ),
            ),
            if (_suggestions.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  for (final ing in _suggestions)
                    ActionChip(
                      avatar: const Icon(Icons.auto_awesome, size: 16),
                      label: Text(ing.name),
                      onPressed: () => _pickSuggestion(ing),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _qtyController,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(
                      labelText: l10n.quantityOptional,
                    ),
                  ),
                ),
                if (units.isNotEmpty) ...[
                  const SizedBox(width: 10),
                  Expanded(
                    child: DropdownButtonFormField<String?>(
                      initialValue: _unitCode,
                      isExpanded: true,
                      decoration: InputDecoration(labelText: l10n.unit),
                      items: [
                        const DropdownMenuItem<String?>(
                          value: null,
                          child: Text('—'),
                        ),
                        for (final u in units)
                          DropdownMenuItem<String?>(
                            value: u.code,
                            child: Text('${u.symbol} (${u.name})'),
                          ),
                      ],
                      onChanged: (value) => setState(() => _unitCode = value),
                    ),
                  ),
                ],
              ],
            ),
            if (aisles.isNotEmpty) ...[
              const SizedBox(height: 12),
              DropdownButtonFormField<String?>(
                initialValue: _categoryCode,
                isExpanded: true,
                decoration: InputDecoration(labelText: l10n.aisleAuto),
                items: [
                  DropdownMenuItem<String?>(
                    value: null,
                    child: Text(l10n.aisleAuto),
                  ),
                  for (final aisle in aisles)
                    DropdownMenuItem<String?>(
                      value: aisle.code,
                      child: Text(aisle.name),
                    ),
                ],
                onChanged: (value) => setState(() => _categoryCode = value),
              ),
            ],
            const SizedBox(height: 12),
            TextField(
              controller: _noteController,
              decoration: InputDecoration(labelText: l10n.notesOptional),
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
            ],
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _saving ? null : _submit,
              child: Text(_saving ? l10n.saving : l10n.addItem),
            ),
          ],
        ),
      ),
    );
  }
}

class _ShoppingItemTile extends StatelessWidget {
  const _ShoppingItemTile({
    required this.item,
    required this.sourceLabel,
    required this.canEdit,
    required this.onToggle,
    required this.onChangeCategory,
    required this.onDelete,
  });

  final ShoppingItem item;
  final String sourceLabel;
  final bool canEdit;
  final VoidCallback onToggle;
  final VoidCallback onChangeCategory;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final subtitleParts = <String>[
      if (item.formattedAmount != null) item.formattedAmount!,
      sourceLabel,
      if (item.note.isNotEmpty) item.note,
    ];

    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Card(
        child: ListTile(
          onTap: onToggle,
          leading: Checkbox(
            value: item.isChecked,
            onChanged: (_) => onToggle(),
          ),
          title: Text(
            item.displayName,
            style: TextStyle(
              decoration: item.isChecked ? TextDecoration.lineThrough : null,
            ),
          ),
          subtitle: Text(subtitleParts.join(' · ')),
          trailing: canEdit
              ? PopupMenuButton<String>(
                  onSelected: (action) {
                    if (action == 'category') {
                      onChangeCategory();
                    } else if (action == 'delete') {
                      onDelete();
                    }
                  },
                  itemBuilder: (_) => [
                    PopupMenuItem(
                      value: 'category',
                      child: Text(l10n.changeCategory),
                    ),
                    PopupMenuItem(
                      value: 'delete',
                      child: Text(l10n.deleteMeal),
                    ),
                  ],
                )
              : null,
        ),
      ),
    );
  }
}

class _GeneratePreviewSheet extends ConsumerStatefulWidget {
  const _GeneratePreviewSheet({
    required this.householdId,
    required this.from,
    required this.to,
  });

  final String householdId;
  final String from;
  final String to;

  @override
  ConsumerState<_GeneratePreviewSheet> createState() =>
      _GeneratePreviewSheetState();
}

class _GeneratePreviewSheetState extends ConsumerState<_GeneratePreviewSheet> {
  List<GeneratedShoppingPreviewItem> _items = const [];
  bool _loading = true;
  bool _applying = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _loadPreview();
  }

  Future<void> _loadPreview() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await ref
          .read(authControllerProvider.notifier)
          .runAuthenticated(
            (token) => ref
                .read(shoppingRepositoryProvider)
                .generateFromMealPlan(
                  token,
                  widget.householdId,
                  from: widget.from,
                  to: widget.to,
                  preview: true,
                ),
          );
      if (mounted) {
        setState(() {
          _items = res.items;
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

  Future<void> _apply() async {
    setState(() => _applying = true);
    try {
      await ref.read(authControllerProvider.notifier).runAuthenticated((token) {
        return ref
            .read(shoppingRepositoryProvider)
            .generateFromMealPlan(
              token,
              widget.householdId,
              from: widget.from,
              to: widget.to,
              preview: false,
            );
      });
      if (mounted) {
        Navigator.of(context).pop(true);
      }
    } on ApiException catch (error) {
      if (mounted) {
        setState(() {
          _error = error;
          _applying = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.generatePreviewTitle,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 12),
            if (_loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_error != null)
              Text(
                localizedErrorMessage(l10n, _error!),
                style: TextStyle(color: theme.colorScheme.error),
              )
            else if (_items.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Text(l10n.generatePreviewEmpty),
              )
            else
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final item in _items)
                      ListTile(
                        dense: true,
                        title: Text(item.displayName),
                        subtitle: Text(
                          '${item.quantity} ${item.unitSymbol} · ${item.categoryName}',
                        ),
                        trailing: Chip(
                          label: Text(
                            item.action == 'update'
                                ? l10n.actionUpdate
                                : l10n.actionAdd,
                          ),
                          visualDensity: VisualDensity.compact,
                        ),
                      ),
                  ],
                ),
              ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: _applying
                        ? null
                        : () => Navigator.of(context).pop(false),
                    child: Text(l10n.cancel),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    onPressed: _applying || _items.isEmpty ? null : _apply,
                    child: Text(_applying ? l10n.saving : l10n.generateApply),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
