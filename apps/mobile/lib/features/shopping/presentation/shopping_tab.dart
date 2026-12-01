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
  final _quickAddController = TextEditingController();
  ShoppingListData? _list;
  List<TaxonomyItem> _aisles = const [];
  bool _loading = true;
  bool _adding = false;
  Object? _error;

  bool get _canEdit => widget.household.role != 'restricted';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _quickAddController.dispose();
    super.dispose();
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
            final aisles = _aisles.isNotEmpty
                ? _aisles
                : (await ref.read(recipeRepositoryProvider).getMetadata(token))
                      .shoppingCategories;
            return (list, aisles);
          });
      if (mounted) {
        setState(() {
          _list = result.$1;
          _aisles = result.$2;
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

  Future<void> _addQuickItem() async {
    final name = _quickAddController.text.trim();
    if (name.isEmpty || _adding) return;

    setState(() => _adding = true);
    try {
      await ref.read(authControllerProvider.notifier).runAuthenticated((token) {
        return ref
            .read(shoppingRepositoryProvider)
            .addItem(token, widget.household.id, displayName: name);
      });
      _quickAddController.clear();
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
    } finally {
      if (mounted) {
        setState(() => _adding = false);
      }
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
      _aisles = const [];
      _load();
    });

    // Group unchecked items by category, then put checked items at the bottom.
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
      body: Column(
        children: [
          if (_canEdit)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _quickAddController,
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) => _addQuickItem(),
                      decoration: InputDecoration(
                        hintText: l10n.addShoppingItemHint,
                        prefixIcon: const Icon(Icons.add_shopping_cart),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: _adding ? null : _addQuickItem,
                    child: Text(l10n.addItem),
                  ),
                ],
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
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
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
          ),
        ],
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
