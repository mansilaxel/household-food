import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/config/timezones.dart';
import '../../../core/l10n/locale_provider.dart';
import '../../../core/network/api_exception.dart';
import '../../../l10n/app_localizations.dart';
import '../../auth/domain/auth_models.dart';
import '../../auth/presentation/account_screen.dart';
import '../../recipes/data/recipe_repository.dart';
import '../../recipes/presentation/dietary_profile_screen.dart';
import '../data/household_repository.dart';
import '../domain/household_models.dart';
import 'household_controller.dart';
import 'household_sheets.dart';

class HouseholdSettingsScreen extends ConsumerWidget {
  const HouseholdSettingsScreen({required this.session, super.key});

  final AuthSession session;

  Future<void> _openDietaryProfile(
    BuildContext context,
    WidgetRef ref,
    Household household,
  ) async {
    try {
      final metadata = await ref
          .read(recipeRepositoryProvider)
          .getMetadata(session.accessToken);
      if (!context.mounted) return;
      await Navigator.of(context).push<bool>(
        MaterialPageRoute(
          builder: (_) => DietaryProfileScreen(
            session: session,
            household: household,
            metadata: metadata,
          ),
        ),
      );
    } on ApiException catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final household = ref.watch(activeHouseholdProvider);
    final households = ref.watch(householdControllerProvider).value ?? const [];
    final activeLanguage = ref.watch(effectiveLanguageCodeProvider);

    if (household == null) {
      return Scaffold(
        appBar: AppBar(title: Text(l10n.householdAndSettings)),
        body: const SizedBox.shrink(),
      );
    }

    return Scaffold(
      appBar: AppBar(title: Text(l10n.householdAndSettings)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            l10n.householdSection,
            style: theme.textTheme.labelLarge?.copyWith(
              color: theme.colorScheme.primary,
            ),
          ),
          const SizedBox(height: 8),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: CircleAvatar(
                    backgroundColor: theme.colorScheme.primaryContainer,
                    foregroundColor: theme.colorScheme.onPrimaryContainer,
                    child: const Icon(Icons.home_outlined),
                  ),
                  title: Text(
                    household.name,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    '${household.roleLabel} · ${household.trackingLabel}',
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.people_outline),
                  title: Text(l10n.tabMembers),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => HouseholdMembersScreen(
                          session: session,
                          household: household,
                        ),
                      ),
                    );
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.mail_outline),
                  title: Text(l10n.tabInvites),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => HouseholdInvitationsScreen(
                          session: session,
                          household: household,
                        ),
                      ),
                    );
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.tune_outlined),
                  title: Text(l10n.householdSettings),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => HouseholdGeneralSettingsScreen(
                          session: session,
                          household: household,
                        ),
                      ),
                    );
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.health_and_safety_outlined),
                  title: Text(l10n.allergensAndDiet),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _openDietaryProfile(context, ref, household),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.swap_horiz_outlined),
                  title: Text(l10n.switchOrAddHousehold),
                  subtitle: households.length > 1
                      ? Text('${households.length} ${l10n.householdsTitle}')
                      : null,
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => showSwitchHouseholdSheet(context, ref),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Text(
            l10n.appAndAccountSection,
            style: theme.textTheme.labelLarge?.copyWith(
              color: theme.colorScheme.primary,
            ),
          ),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Icon(Icons.translate, color: theme.colorScheme.primary),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          l10n.language,
                          style: theme.textTheme.titleMedium,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final option in const [
                        ('en', 'English'),
                        ('nl', 'Nederlands'),
                        ('fr', 'Français'),
                      ])
                        ChoiceChip(
                          label: Text(option.$2),
                          selected: activeLanguage == option.$1,
                          onSelected: (selected) {
                            if (selected) {
                              ref
                                  .read(localeControllerProvider.notifier)
                                  .setLocaleCode(option.$1);
                            }
                          },
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          Card(
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: theme.colorScheme.secondaryContainer,
                foregroundColor: theme.colorScheme.onSecondaryContainer,
                child: const Icon(Icons.manage_accounts_outlined),
              ),
              title: Text(l10n.accountAndSecurity),
              subtitle: Text(
                '${session.user.displayName} · ${session.user.email}',
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => AccountScreen(session: session),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class HouseholdMembersScreen extends ConsumerStatefulWidget {
  const HouseholdMembersScreen({
    required this.session,
    required this.household,
    super.key,
  });

  final AuthSession session;
  final Household household;

  @override
  ConsumerState<HouseholdMembersScreen> createState() =>
      _HouseholdMembersScreenState();
}

class _HouseholdMembersScreenState
    extends ConsumerState<HouseholdMembersScreen> {
  List<HouseholdMember>? _members;
  bool _loading = true;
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
      final members = await ref
          .read(householdRepositoryProvider)
          .listMembers(widget.session.accessToken, widget.household.id);
      if (mounted) {
        setState(() {
          _members = members;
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

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _changeRole(HouseholdMember member, String newRole) async {
    try {
      await ref
          .read(householdRepositoryProvider)
          .changeMemberRole(
            widget.session.accessToken,
            widget.household.id,
            member.userId,
            newRole,
          );
      await _load();
      _showMessage('Updated ${member.displayName} to $newRole');
    } on ApiException catch (error) {
      _showMessage(error.message);
    }
  }

  Future<void> _removeMember(HouseholdMember member) async {
    try {
      await ref
          .read(householdRepositoryProvider)
          .removeMember(
            widget.session.accessToken,
            widget.household.id,
            member.userId,
          );
      await _load();
      _showMessage('Removed ${member.displayName}');
    } on ApiException catch (error) {
      _showMessage(error.message);
    }
  }

  Future<void> _transferOwnership(HouseholdMember member) async {
    try {
      await ref
          .read(householdRepositoryProvider)
          .transferOwnership(
            widget.session.accessToken,
            widget.household.id,
            member.userId,
          );
      ref.invalidate(householdControllerProvider);
      if (mounted) {
        _showMessage('Ownership transferred to ${member.displayName}');
        Navigator.of(context).pop();
      }
    } on ApiException catch (error) {
      _showMessage(error.message);
    }
  }

  Future<void> _leaveHousehold() async {
    try {
      await ref
          .read(householdRepositoryProvider)
          .leave(widget.session.accessToken, widget.household.id);
      await ref
          .read(householdControllerProvider.notifier)
          .removeHousehold(widget.household.id);
      if (mounted) {
        _showMessage('Left ${widget.household.name}');
        Navigator.of(context).popUntil((route) => route.isFirst);
      }
    } on ApiException catch (error) {
      _showMessage(error.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final members = _members ?? const [];

    return Scaffold(
      appBar: AppBar(title: Text(l10n.tabMembers)),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(_error!, textAlign: TextAlign.center),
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
                padding: const EdgeInsets.all(16),
                children: [
                  for (final member in members)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Card(
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: theme.colorScheme.primaryContainer,
                            foregroundColor:
                                theme.colorScheme.onPrimaryContainer,
                            child: Text(
                              member.displayName.isNotEmpty
                                  ? member.displayName[0].toUpperCase()
                                  : '?',
                            ),
                          ),
                          title: Text(member.displayName),
                          subtitle: Text(
                            '${member.roleLabel} · ${member.email}',
                          ),
                          trailing: widget.household.isOwner && !member.isOwner
                              ? PopupMenuButton<String>(
                                  onSelected: (action) {
                                    switch (action) {
                                      case 'make_member':
                                        _changeRole(member, 'member');
                                      case 'make_restricted':
                                        _changeRole(member, 'restricted');
                                      case 'transfer':
                                        _transferOwnership(member);
                                      case 'remove':
                                        _removeMember(member);
                                    }
                                  },
                                  itemBuilder: (_) => [
                                    if (member.role != 'member')
                                      const PopupMenuItem(
                                        value: 'make_member',
                                        child: Text('Make member'),
                                      ),
                                    if (member.role != 'restricted')
                                      const PopupMenuItem(
                                        value: 'make_restricted',
                                        child: Text('Make restricted'),
                                      ),
                                    const PopupMenuItem(
                                      value: 'transfer',
                                      child: Text('Transfer ownership'),
                                    ),
                                    const PopupMenuItem(
                                      value: 'remove',
                                      child: Text('Remove member'),
                                    ),
                                  ],
                                )
                              : null,
                        ),
                      ),
                    ),
                  if (!widget.household.isOwner) ...[
                    const SizedBox(height: 16),
                    OutlinedButton.icon(
                      onPressed: _leaveHousehold,
                      icon: const Icon(Icons.exit_to_app),
                      label: const Text('Leave household'),
                    ),
                  ],
                ],
              ),
            ),
    );
  }
}

class HouseholdInvitationsScreen extends ConsumerStatefulWidget {
  const HouseholdInvitationsScreen({
    required this.session,
    required this.household,
    super.key,
  });

  final AuthSession session;
  final Household household;

  @override
  ConsumerState<HouseholdInvitationsScreen> createState() =>
      _HouseholdInvitationsScreenState();
}

class _HouseholdInvitationsScreenState
    extends ConsumerState<HouseholdInvitationsScreen> {
  List<PendingInvitation>? _invitations;
  CreatedInvitation? _latestInvitation;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (widget.household.canInvite) {
      _load();
    } else {
      _loading = false;
    }
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final invites = await ref
          .read(householdRepositoryProvider)
          .listInvitations(widget.session.accessToken, widget.household.id);
      if (mounted) {
        setState(() {
          _invitations = invites;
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

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _createInvite(String role) async {
    try {
      final created = await ref
          .read(householdRepositoryProvider)
          .createInvitation(
            widget.session.accessToken,
            widget.household.id,
            role,
          );
      if (mounted) {
        setState(() => _latestInvitation = created);
      }
      await _load();
    } on ApiException catch (error) {
      _showMessage(error.message);
    }
  }

  Future<void> _revokeInvite(String invitationId) async {
    try {
      await ref
          .read(householdRepositoryProvider)
          .revokeInvitation(
            widget.session.accessToken,
            widget.household.id,
            invitationId,
          );
      await _load();
      _showMessage('Invitation revoked');
    } on ApiException catch (error) {
      _showMessage(error.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);

    if (!widget.household.canInvite) {
      return Scaffold(
        appBar: AppBar(title: Text(l10n.tabInvites)),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Text(
              l10n.ownerOnlyInvites,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ),
      );
    }

    final invites = _invitations ?? const [];

    return Scaffold(
      appBar: AppBar(title: Text(l10n.tabInvites)),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(_error!, textAlign: TextAlign.center),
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
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Create invite link',
                          style: theme.textTheme.titleMedium,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Invitations expire after 7 days, are single-use, and '
                          'cannot grant ownership.',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: FilledButton.icon(
                                onPressed: () => _createInvite('member'),
                                icon: const Icon(Icons.person_add_outlined),
                                label: const Text('Invite member'),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: FilledButton.tonalIcon(
                                onPressed: () => _createInvite('restricted'),
                                icon: const Icon(Icons.visibility_outlined),
                                label: const Text('Restricted'),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                if (_latestInvitation != null) ...[
                  const SizedBox(height: 12),
                  Card(
                    color: theme.colorScheme.primaryContainer.withValues(
                      alpha: 0.45,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            'Share this one-time link (shown once)',
                            style: theme.textTheme.titleSmall,
                          ),
                          const SizedBox(height: 8),
                          SelectableText(
                            _latestInvitation!.shareLink,
                            style: const TextStyle(fontFamily: 'monospace'),
                          ),
                          const SizedBox(height: 10),
                          FilledButton.icon(
                            onPressed: () async {
                              await Clipboard.setData(
                                ClipboardData(
                                  text: _latestInvitation!.shareLink,
                                ),
                              );
                              _showMessage('Invite link copied');
                            },
                            icon: const Icon(Icons.copy_outlined),
                            label: const Text('Copy invite link'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                Text(
                  'Pending invitations (${invites.length})',
                  style: theme.textTheme.titleSmall,
                ),
                const SizedBox(height: 8),
                if (invites.isEmpty)
                  Text(
                    'No active invitations.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  )
                else
                  for (final invite in invites)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Card(
                        child: ListTile(
                          leading: const Icon(Icons.mail_outline),
                          title: Text('${invite.roleLabel} invitation'),
                          subtitle: Text(
                            'Expires ${invite.expiresAt.split('T').first}',
                          ),
                          trailing: widget.household.isOwner
                              ? IconButton(
                                  tooltip: 'Revoke',
                                  onPressed: () => _revokeInvite(invite.id),
                                  icon: const Icon(Icons.delete_outline),
                                )
                              : null,
                        ),
                      ),
                    ),
              ],
            ),
    );
  }
}

class HouseholdGeneralSettingsScreen extends ConsumerStatefulWidget {
  const HouseholdGeneralSettingsScreen({
    required this.session,
    required this.household,
    super.key,
  });

  final AuthSession session;
  final Household household;

  @override
  ConsumerState<HouseholdGeneralSettingsScreen> createState() =>
      _HouseholdGeneralSettingsScreenState();
}

class _HouseholdGeneralSettingsScreenState
    extends ConsumerState<HouseholdGeneralSettingsScreen> {
  late final TextEditingController _nameController;
  late String _timezone;
  late String _trackingMode;
  late bool _allowMemberInvites;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.household.name);
    _timezone = widget.household.timezone;
    _trackingMode = widget.household.trackingMode;
    _allowMemberInvites = widget.household.allowMemberInvites;
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _pickTimezone(BuildContext context) async {
    final detected = await ref.read(deviceTimezoneProvider.future);
    if (!context.mounted) return;
    final options = timezoneOptionsIncluding(_timezone, detected);
    final selected = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => _TimezonePickerSheet(
        options: options,
        selected: _timezone,
        deviceTimezone: detected,
      ),
    );

    if (selected != null && mounted) {
      setState(() => _timezone = selected);
    }
  }

  Future<void> _saveSettings() async {
    setState(() => _saving = true);
    try {
      final updated = await ref
          .read(householdRepositoryProvider)
          .update(
            widget.session.accessToken,
            widget.household.id,
            name: _nameController.text.trim(),
            timezone: _timezone,
            trackingMode: _trackingMode,
            allowMemberInvites: _allowMemberInvites,
          );
      ref.read(householdControllerProvider.notifier).replaceHousehold(updated);
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..clearSnackBars()
          ..showSnackBar(
            SnackBar(content: Text(AppLocalizations.of(context).settingsSaved)),
          );
      }
    } on ApiException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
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
    final editable = widget.household.isOwner;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.householdSettings)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _nameController,
            enabled: editable,
            decoration: InputDecoration(labelText: l10n.householdName),
          ),
          const SizedBox(height: 14),
          Card(
            clipBehavior: Clip.antiAlias,
            child: ListTile(
              leading: const Icon(Icons.schedule_outlined),
              title: Text(l10n.timezone),
              subtitle: Text(_timezone),
              trailing: editable ? const Icon(Icons.chevron_right) : null,
              onTap: editable ? () => _pickTimezone(context) : null,
            ),
          ),
          const SizedBox(height: 16),
          Text(l10n.trackingMode, style: theme.textTheme.titleSmall),
          const SizedBox(height: 8),
          SegmentedButton<String>(
            segments: [
              ButtonSegment(value: 'plan_only', label: Text(l10n.modePlan)),
              ButtonSegment(value: 'cook', label: Text(l10n.modeCook)),
              ButtonSegment(
                value: 'optimizer',
                label: Text(l10n.modeOptimizer),
              ),
            ],
            selected: {_trackingMode},
            onSelectionChanged: editable
                ? (selection) => setState(() => _trackingMode = selection.first)
                : null,
          ),
          const SizedBox(height: 12),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(l10n.allowMemberInvites),
            subtitle: Text(l10n.allowMemberInvitesSubtitle),
            value: _allowMemberInvites,
            onChanged: editable
                ? (value) => setState(() => _allowMemberInvites = value)
                : null,
          ),
          if (editable) ...[
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: _saving ? null : _saveSettings,
              icon: _saving
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.save_outlined),
              label: Text(_saving ? l10n.saving : l10n.saveSettings),
            ),
          ] else ...[
            const SizedBox(height: 12),
            Text(
              l10n.ownerOnlySettings,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _TimezonePickerSheet extends StatefulWidget {
  const _TimezonePickerSheet({
    required this.options,
    required this.selected,
    required this.deviceTimezone,
  });

  final List<String> options;
  final String selected;
  final String deviceTimezone;

  @override
  State<_TimezonePickerSheet> createState() => _TimezonePickerSheetState();
}

class _TimezonePickerSheetState extends State<_TimezonePickerSheet> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final filtered = widget.options.where((tz) {
      if (_query.isEmpty) return true;
      return tz.toLowerCase().contains(_query.toLowerCase());
    }).toList();

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.65,
      minChildSize: 0.4,
      maxChildSize: 0.9,
      builder: (context, scrollController) {
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    l10n.householdTimezone,
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    decoration: InputDecoration(
                      hintText: l10n.filterTimezones,
                      prefixIcon: const Icon(Icons.search),
                    ),
                    onChanged: (value) => setState(() => _query = value.trim()),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView.builder(
                controller: scrollController,
                itemCount: filtered.length,
                itemBuilder: (context, index) {
                  final tz = filtered[index];
                  final isSelected = tz == widget.selected;
                  final isDevice = tz == widget.deviceTimezone;
                  return ListTile(
                    title: Text(tz),
                    subtitle: isDevice ? Text(l10n.deviceTimezone) : null,
                    trailing: isSelected
                        ? Icon(Icons.check, color: theme.colorScheme.primary)
                        : null,
                    onTap: () => Navigator.of(context).pop(tz),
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
