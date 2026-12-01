import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/network/api_exception.dart';
import '../../../l10n/app_localizations.dart';
import '../../auth/domain/auth_models.dart';
import '../../household/domain/household_models.dart';
import '../data/recipe_repository.dart';
import '../domain/recipe_models.dart';

class DietaryProfileScreen extends ConsumerStatefulWidget {
  const DietaryProfileScreen({
    required this.session,
    required this.household,
    required this.metadata,
    super.key,
  });

  final AuthSession session;
  final Household household;
  final CatalogMetadata metadata;

  @override
  ConsumerState<DietaryProfileScreen> createState() =>
      _DietaryProfileScreenState();
}

class _DietaryProfileScreenState extends ConsumerState<DietaryProfileScreen> {
  final Set<String> _allergens = {};
  final Set<String> _diets = {};
  List<String> _householdAllergens = const [];
  bool _loading = true;
  bool _saving = false;
  String? _error;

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
      final profile = await ref
          .read(recipeRepositoryProvider)
          .getDietaryProfile(widget.session.accessToken, widget.household.id);
      if (mounted) {
        setState(() {
          _allergens
            ..clear()
            ..addAll(profile.memberAllergens);
          _diets
            ..clear()
            ..addAll(profile.memberDiets.map((d) => d.dietCode));
          _householdAllergens = profile.householdAllergens;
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

  Future<void> _save() async {
    final l10n = AppLocalizations.of(context);
    setState(() => _saving = true);
    try {
      final updated = await ref
          .read(recipeRepositoryProvider)
          .updateDietaryProfile(
            widget.session.accessToken,
            widget.household.id,
            allergens: _allergens.toList(),
            diets: [
              for (final code in _diets)
                DietPreference(dietCode: code, isHard: false),
            ],
          );
      if (mounted) {
        setState(() => _householdAllergens = updated.householdAllergens);
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(l10n.dietaryProfileSaved)));
        Navigator.of(context).pop(true);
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
      appBar: AppBar(title: Text(l10n.allergensAndDiet)),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(_error!),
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
                Card(
                  color: theme.colorScheme.secondaryContainer.withValues(
                    alpha: 0.45,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.info_outline,
                          color: theme.colorScheme.onSecondaryContainer,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            l10n.allergenDisclaimer,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSecondaryContainer,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (_householdAllergens.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(
                    l10n.householdAllergensSummary(
                      _householdAllergens
                          .map(widget.metadata.allergenName)
                          .join(', '),
                    ),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.error,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
                const SizedBox(height: 18),
                Text(l10n.myAllergensTitle, style: theme.textTheme.titleMedium),
                const SizedBox(height: 4),
                Text(
                  l10n.myAllergensDesc,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final allergen in widget.metadata.allergens)
                      FilterChip(
                        selected: _allergens.contains(allergen.code),
                        selectedColor: theme.colorScheme.errorContainer,
                        label: Text(allergen.name),
                        onSelected: (selected) {
                          setState(() {
                            if (selected) {
                              _allergens.add(allergen.code);
                            } else {
                              _allergens.remove(allergen.code);
                            }
                          });
                        },
                      ),
                  ],
                ),
                const SizedBox(height: 22),
                Text(l10n.myDietsTitle, style: theme.textTheme.titleMedium),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final diet in widget.metadata.diets)
                      FilterChip(
                        selected: _diets.contains(diet.code),
                        label: Text(diet.name),
                        onSelected: (selected) {
                          setState(() {
                            if (selected) {
                              _diets.add(diet.code);
                            } else {
                              _diets.remove(diet.code);
                            }
                          });
                        },
                      ),
                  ],
                ),
                const SizedBox(height: 24),
                FilledButton.icon(
                  onPressed: _saving ? null : _save,
                  icon: _saving
                      ? const SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.save_outlined),
                  label: Text(_saving ? l10n.saving : l10n.save),
                ),
              ],
            ),
    );
  }
}
