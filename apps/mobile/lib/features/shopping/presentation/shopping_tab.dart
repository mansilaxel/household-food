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
    final addedAny = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => _AddShoppingItemSheet(
        householdId: widget.household.id,
        metadata: _metadata,
        onItemAdded: _load,
      ),
    );
    if (addedAny == true) {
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
    required this.onItemAdded,
  });

  final String householdId;
  final CatalogMetadata? metadata;
  final VoidCallback onItemAdded;

  @override
  ConsumerState<_AddShoppingItemSheet> createState() =>
      _AddShoppingItemSheetState();
}

class _AddShoppingItemSheetState extends ConsumerState<_AddShoppingItemSheet> {
  final _inputController = TextEditingController();
  final _focusNode = FocusNode();

  List<ShoppingSuggestion> _suggestions = const [];
  bool _saving = false;
  bool _addedAny = false;
  String? _lastAddedLabel;
  String? _error;
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    _inputController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  ParsedShoppingInput get _parsed => parseShoppingInput(_inputController.text);

  void _onInputChanged(String value) {
    setState(() => _error = null);
    final parsed = parseShoppingInput(value);
    _debounce?.cancel();
    if (parsed.term.isEmpty) {
      if (_suggestions.isNotEmpty) {
        setState(() => _suggestions = const []);
      }
      return;
    }

    _debounce = Timer(const Duration(milliseconds: 120), () async {
      try {
        final results = await ref
            .read(authControllerProvider.notifier)
            .runAuthenticated(
              (token) => ref
                  .read(shoppingRepositoryProvider)
                  .suggestItems(token, widget.householdId, parsed.term),
            );
        if (mounted && _parsed.term == parsed.term) {
          setState(() => _suggestions = results);
        }
      } on ApiException {
        // Ignore suggestion errors; free-text add still works.
      }
    });
  }

  Future<void> _addDirectly({
    required String displayName,
    String? ingredientId,
    String? categoryCode,
    String? quantity,
    String? unitCode,
    String note = '',
  }) async {
    if (_saving || displayName.trim().isEmpty) return;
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
              ingredientId: ingredientId,
              displayName: ingredientId == null ? displayName.trim() : null,
              categoryCode: categoryCode,
              quantity: quantity,
              unitCode: quantity != null ? unitCode : null,
              note: note,
            );
      });
      widget.onItemAdded();
      if (mounted) {
        final qtyPrefix = quantity != null
            ? (unitCode != null && unitCode != 'pcs'
                  ? '$quantity $unitCode '
                  : '$quantity ')
            : '';
        setState(() {
          _addedAny = true;
          _lastAddedLabel = '$qtyPrefix$displayName';
          _inputController.clear();
          _suggestions = const [];
          _saving = false;
        });
        _focusNode.requestFocus();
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

  Future<void> _openDetails({
    required String initialName,
    String? ingredientId,
    String? initialCategoryCode,
    String? initialQuantity,
    String? initialUnitCode,
  }) async {
    final result = await showDialog<_ItemDetailsResult>(
      context: context,
      builder: (_) => _ShoppingItemDetailsDialog(
        initialName: initialName,
        initialCategoryCode: initialCategoryCode,
        initialQuantity: initialQuantity,
        initialUnitCode: initialUnitCode,
        metadata: widget.metadata,
      ),
    );
    if (result == null || !mounted) return;

    // If user renamed the item away from the ingredient, treat it as custom display_name.
    final keepIngredient =
        ingredientId != null &&
        result.name.toLowerCase() == initialName.toLowerCase();

    await _addDirectly(
      displayName: result.name,
      ingredientId: keepIngredient ? ingredientId : null,
      categoryCode: result.categoryCode,
      quantity: result.quantity,
      unitCode: result.unitCode,
      note: result.note,
    );
  }

  void _submitTyped() {
    final parsed = _parsed;
    if (parsed.term.isEmpty) return;
    _addDirectly(
      displayName: parsed.term,
      quantity: parsed.quantity,
      unitCode: parsed.unitCode,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final parsed = _parsed;
    final qtyBadge = parsed.quantity != null
        ? (parsed.unitCode != null && parsed.unitCode != 'pcs'
              ? '${parsed.quantity} ${parsed.unitCode}'
              : parsed.quantity!)
        : null;

    return PopScope(
      onPopInvokedWithResult: (didPop, _) {},
      child: Padding(
        padding: EdgeInsets.fromLTRB(16, 0, 16, bottomInset + 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.addShoppingItem,
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () => Navigator.of(context).pop(_addedAny),
                  child: Text(l10n.done),
                ),
              ],
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _inputController,
              focusNode: _focusNode,
              autofocus: true,
              textInputAction: TextInputAction.done,
              onChanged: _onInputChanged,
              onSubmitted: (_) => _submitTyped(),
              decoration: InputDecoration(
                hintText: l10n.addShoppingItemHint,
                prefixIcon: const Icon(Icons.add_shopping_cart),
                suffixIcon: parsed.term.isNotEmpty
                    ? IconButton(
                        tooltip: l10n.addItem,
                        onPressed: _saving ? null : _submitTyped,
                        icon: const Icon(Icons.add_circle_outline),
                      )
                    : null,
              ),
            ),
            if (_lastAddedLabel != null) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  Icon(
                    Icons.check_circle_outline,
                    size: 16,
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      _lastAddedLabel!,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
            ],
            if (parsed.term.isNotEmpty) ...[
              const SizedBox(height: 8),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 260),
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final s in _suggestions)
                      ListTile(
                        dense: true,
                        contentPadding: const EdgeInsets.only(left: 4),
                        leading: const Icon(Icons.add, size: 20),
                        title: Text(
                          qtyBadge != null
                              ? '$qtyBadge ${s.displayName}'
                              : s.displayName,
                        ),
                        subtitle: Text(s.categoryName),
                        onTap: _saving
                            ? null
                            : () => _addDirectly(
                                displayName: s.displayName,
                                ingredientId: s.ingredientId,
                                categoryCode: s.categoryCode,
                                quantity: parsed.quantity,
                                unitCode: parsed.unitCode ?? s.defaultUnitCode,
                              ),
                        onLongPress: _saving
                            ? null
                            : () => _openDetails(
                                initialName: s.displayName,
                                ingredientId: s.ingredientId,
                                initialCategoryCode: s.categoryCode,
                                initialQuantity: parsed.quantity,
                                initialUnitCode:
                                    parsed.unitCode ?? s.defaultUnitCode,
                              ),
                        trailing: IconButton(
                          tooltip: l10n.changeCategory,
                          icon: const Icon(Icons.more_horiz),
                          onPressed: _saving
                              ? null
                              : () => _openDetails(
                                  initialName: s.displayName,
                                  ingredientId: s.ingredientId,
                                  initialCategoryCode: s.categoryCode,
                                  initialQuantity: parsed.quantity,
                                  initialUnitCode:
                                      parsed.unitCode ?? s.defaultUnitCode,
                                ),
                        ),
                      ),
                    ListTile(
                      dense: true,
                      contentPadding: const EdgeInsets.only(left: 4),
                      leading: const Icon(Icons.add_circle_outline, size: 20),
                      title: Text(
                        qtyBadge != null
                            ? '${l10n.addItem}: $qtyBadge ${parsed.term}'
                            : '${l10n.addItem}: ${parsed.term}',
                      ),
                      subtitle: Text(l10n.aisleAuto),
                      onTap: _saving ? null : _submitTyped,
                      onLongPress: _saving
                          ? null
                          : () => _openDetails(
                              initialName: parsed.term,
                              initialQuantity: parsed.quantity,
                              initialUnitCode: parsed.unitCode,
                            ),
                      trailing: IconButton(
                        tooltip: l10n.changeCategory,
                        icon: const Icon(Icons.more_horiz),
                        onPressed: _saving
                            ? null
                            : () => _openDetails(
                                initialName: parsed.term,
                                initialQuantity: parsed.quantity,
                                initialUnitCode: parsed.unitCode,
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ItemDetailsResult {
  const _ItemDetailsResult({
    required this.name,
    this.quantity,
    this.unitCode,
    this.categoryCode,
    this.note = '',
  });

  final String name;
  final String? quantity;
  final String? unitCode;
  final String? categoryCode;
  final String note;
}

class _ShoppingItemDetailsDialog extends StatefulWidget {
  const _ShoppingItemDetailsDialog({
    required this.initialName,
    this.initialCategoryCode,
    this.initialQuantity,
    this.initialUnitCode,
    this.metadata,
  });

  final String initialName;
  final String? initialCategoryCode;
  final String? initialQuantity;
  final String? initialUnitCode;
  final CatalogMetadata? metadata;

  @override
  State<_ShoppingItemDetailsDialog> createState() =>
      _ShoppingItemDetailsDialogState();
}

class _ShoppingItemDetailsDialogState
    extends State<_ShoppingItemDetailsDialog> {
  late final TextEditingController _nameController;
  late final TextEditingController _qtyController;
  late final TextEditingController _noteController;
  String? _unitCode;
  String? _categoryCode;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.initialName);
    _qtyController = TextEditingController(text: widget.initialQuantity ?? '');
    _noteController = TextEditingController();
    _unitCode = widget.initialUnitCode;
    _categoryCode = widget.initialCategoryCode;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _qtyController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final aisles = widget.metadata?.shoppingCategories ?? const [];
    final units = widget.metadata?.units ?? const [];
    final validUnit = units.any((u) => u.code == _unitCode) ? _unitCode : null;
    final validAisle = aisles.any((a) => a.code == _categoryCode)
        ? _categoryCode
        : null;

    return AlertDialog(
      title: Text(l10n.addShoppingItem),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _nameController,
              decoration: InputDecoration(labelText: l10n.addShoppingItemHint),
            ),
            const SizedBox(height: 10),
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
                      initialValue: validUnit,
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
              const SizedBox(height: 10),
              DropdownButtonFormField<String?>(
                initialValue: validAisle,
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
            const SizedBox(height: 10),
            TextField(
              controller: _noteController,
              decoration: InputDecoration(labelText: l10n.notesOptional),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(null),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: () {
            final name = _nameController.text.trim();
            if (name.isEmpty) return;
            final rawQty = _qtyController.text.trim().replaceAll(',', '.');
            final parsedQty = double.tryParse(rawQty);
            Navigator.of(context).pop(
              _ItemDetailsResult(
                name: name,
                quantity: (parsedQty != null && parsedQty > 0) ? rawQty : null,
                unitCode: validUnit,
                categoryCode: validAisle,
                note: _noteController.text.trim(),
              ),
            );
          },
          child: Text(l10n.addItem),
        ),
      ],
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
