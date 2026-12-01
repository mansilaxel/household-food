import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/network/api_exception.dart';
import '../../../l10n/app_localizations.dart';
import '../domain/household_models.dart';
import 'household_controller.dart';

Future<Household?> showCreateHouseholdSheet(
  BuildContext context,
  WidgetRef ref,
) async {
  final l10n = AppLocalizations.of(context);
  final name = await showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => _NameInputSheet(
      title: l10n.newHousehold,
      subtitle: l10n.newHouseholdSubtitle,
      label: l10n.householdName,
      hint: 'Our home',
      submitLabel: l10n.createHousehold,
      capitalization: TextCapitalization.words,
    ),
  );

  if (name == null || name.isEmpty || !context.mounted) {
    return null;
  }

  try {
    final created = await ref
        .read(householdControllerProvider.notifier)
        .create(name);
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Created $name')));
    }
    return created;
  } on ApiException catch (error) {
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error.message)));
    }
    return null;
  }
}

Future<Household?> showJoinHouseholdSheet(
  BuildContext context,
  WidgetRef ref,
) async {
  final l10n = AppLocalizations.of(context);
  final token = await showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => _NameInputSheet(
      title: l10n.joinHouseholdTitle,
      subtitle: l10n.joinHouseholdSubtitle,
      label: l10n.inviteLinkOrToken,
      hint: 'flourish://invite/...',
      submitLabel: l10n.joinHousehold,
      capitalization: TextCapitalization.none,
    ),
  );

  if (token == null || token.isEmpty || !context.mounted) {
    return null;
  }

  try {
    final joined = await ref
        .read(householdControllerProvider.notifier)
        .acceptInvitation(token);
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Joined ${joined.name}')));
    }
    return joined;
  } on ApiException catch (error) {
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error.message)));
    }
    return null;
  }
}

Future<void> showSwitchHouseholdSheet(
  BuildContext context,
  WidgetRef ref,
) async {
  final action = await showModalBottomSheet<_SwitchSheetResult>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => const _SwitchHouseholdSheet(),
  );

  if (action == null || !context.mounted) {
    return;
  }

  switch (action.type) {
    case _SwitchSheetAction.select:
      if (action.householdId != null) {
        await ref
            .read(activeHouseholdIdProvider.notifier)
            .setActive(action.householdId);
      }
    case _SwitchSheetAction.create:
      await showCreateHouseholdSheet(context, ref);
    case _SwitchSheetAction.join:
      await showJoinHouseholdSheet(context, ref);
  }
}

enum _SwitchSheetAction { select, create, join }

class _SwitchSheetResult {
  const _SwitchSheetResult(this.type, [this.householdId]);

  final _SwitchSheetAction type;
  final String? householdId;
}

class _SwitchHouseholdSheet extends ConsumerWidget {
  const _SwitchHouseholdSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final households = ref.watch(householdControllerProvider).value ?? const [];
    final active = ref.watch(activeHouseholdProvider);

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Text(
                l10n.householdsTitle,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final household in households)
                    ListTile(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      leading: CircleAvatar(
                        backgroundColor: household.id == active?.id
                            ? theme.colorScheme.primaryContainer
                            : theme.colorScheme.surfaceContainerHighest,
                        foregroundColor: household.id == active?.id
                            ? theme.colorScheme.onPrimaryContainer
                            : theme.colorScheme.onSurfaceVariant,
                        child: const Icon(Icons.home_outlined),
                      ),
                      title: Text(
                        household.name,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        '${household.roleLabel} · ${household.trackingLabel}',
                      ),
                      trailing: household.id == active?.id
                          ? Icon(Icons.check, color: theme.colorScheme.primary)
                          : null,
                      onTap: () => Navigator.of(context).pop(
                        _SwitchSheetResult(
                          _SwitchSheetAction.select,
                          household.id,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const Divider(height: 24),
            Row(
              children: [
                Expanded(
                  child: FilledButton.tonalIcon(
                    onPressed: () => Navigator.of(
                      context,
                    ).pop(const _SwitchSheetResult(_SwitchSheetAction.create)),
                    icon: const Icon(Icons.add_home_outlined),
                    label: Text(l10n.newHousehold),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => Navigator.of(context)
                        .pop(const _SwitchSheetResult(_SwitchSheetAction.join)),
                    icon: const Icon(Icons.group_add_outlined),
                    label: Text(l10n.joinWithInvite),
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

class _NameInputSheet extends StatefulWidget {
  const _NameInputSheet({
    required this.title,
    required this.subtitle,
    required this.label,
    required this.hint,
    required this.submitLabel,
    required this.capitalization,
  });

  final String title;
  final String subtitle;
  final String label;
  final String hint;
  final String submitLabel;
  final TextCapitalization capitalization;

  @override
  State<_NameInputSheet> createState() => _NameInputSheetState();
}

class _NameInputSheetState extends State<_NameInputSheet> {
  final _controller = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    Navigator.of(context).pop(_controller.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(24, 0, 24, bottomInset + 24),
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.title,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              widget.subtitle,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _controller,
              autofocus: true,
              textCapitalization: widget.capitalization,
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (_) => _submit(),
              decoration: InputDecoration(
                labelText: widget.label,
                hintText: widget.hint,
              ),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'This field cannot be empty.';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),
            FilledButton(onPressed: _submit, child: Text(widget.submitLabel)),
          ],
        ),
      ),
    );
  }
}
