import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/config/timezones.dart';
import '../../../core/network/api_exception.dart';
import '../../../l10n/app_localizations.dart';
import '../../auth/domain/auth_models.dart';
import '../../recipes/presentation/recipes_tab.dart';
import '../data/household_repository.dart';
import '../domain/household_models.dart';
import 'household_controller.dart';

class HouseholdDetailScreen extends ConsumerStatefulWidget {
  const HouseholdDetailScreen({
    required this.session,
    required this.household,
    super.key,
  });

  final AuthSession session;
  final Household household;

  @override
  ConsumerState<HouseholdDetailScreen> createState() =>
      _HouseholdDetailScreenState();
}

class _HouseholdDetailScreenState extends ConsumerState<HouseholdDetailScreen> {
  late Household _household;
  List<HouseholdMember>? _members;
  List<PendingInvitation>? _invitations;
  CreatedInvitation? _latestInvitation;
  bool _loading = true;
  bool _savingSettings = false;
  String? _error;

  late final TextEditingController _nameController;
  late String _timezone;
  late String _trackingMode;
  late bool _allowMemberInvites;

  @override
  void initState() {
    super.initState();
    _household = widget.household;
    _nameController = TextEditingController(text: _household.name);
    _timezone = _household.timezone;
    _trackingMode = _household.trackingMode;
    _allowMemberInvites = _household.allowMemberInvites;
    _load();
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final repo = ref.read(householdRepositoryProvider);
    final token = widget.session.accessToken;

    try {
      final members = await repo.listMembers(token, _household.id);
      List<PendingInvitation>? invites;
      if (_household.canInvite) {
        invites = await repo.listInvitations(token, _household.id);
      }
      if (mounted) {
        setState(() {
          _members = members;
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
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _createInvite(String role) async {
    final repo = ref.read(householdRepositoryProvider);
    try {
      final created = await repo.createInvitation(
        widget.session.accessToken,
        _household.id,
        role,
      );
      if (mounted) {
        setState(() => _latestInvitation = created);
      }
      await _load();
      _showMessage('Invitation created');
    } on ApiException catch (error) {
      _showMessage(error.message);
    }
  }

  Future<void> _revokeInvite(String invitationId) async {
    final repo = ref.read(householdRepositoryProvider);
    try {
      await repo.revokeInvitation(
        widget.session.accessToken,
        _household.id,
        invitationId,
      );
      await _load();
      _showMessage('Invitation revoked');
    } on ApiException catch (error) {
      _showMessage(error.message);
    }
  }

  Future<void> _changeRole(HouseholdMember member, String newRole) async {
    final repo = ref.read(householdRepositoryProvider);
    try {
      await repo.changeMemberRole(
        widget.session.accessToken,
        _household.id,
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
    final repo = ref.read(householdRepositoryProvider);
    try {
      await repo.removeMember(
        widget.session.accessToken,
        _household.id,
        member.userId,
      );
      await _load();
      _showMessage('Removed ${member.displayName}');
    } on ApiException catch (error) {
      _showMessage(error.message);
    }
  }

  Future<void> _transferOwnership(HouseholdMember member) async {
    final repo = ref.read(householdRepositoryProvider);
    try {
      await repo.transferOwnership(
        widget.session.accessToken,
        _household.id,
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
    final repo = ref.read(householdRepositoryProvider);
    try {
      await repo.leave(widget.session.accessToken, _household.id);
      ref
          .read(householdControllerProvider.notifier)
          .removeHousehold(_household.id);
      if (mounted) {
        _showMessage('Left ${_household.name}');
        Navigator.of(context).pop();
      }
    } on ApiException catch (error) {
      _showMessage(error.message);
    }
  }

  Future<void> _saveSettings() async {
    setState(() => _savingSettings = true);
    final repo = ref.read(householdRepositoryProvider);
    try {
      final updated = await repo.update(
        widget.session.accessToken,
        _household.id,
        name: _nameController.text.trim(),
        timezone: _timezone,
        trackingMode: _trackingMode,
        allowMemberInvites: _allowMemberInvites,
      );
      ref.read(householdControllerProvider.notifier).replaceHousehold(updated);
      if (mounted) {
        setState(() => _household = updated);
        _showMessage('Household settings saved');
      }
    } on ApiException catch (error) {
      _showMessage(error.message);
    } finally {
      if (mounted) {
        setState(() => _savingSettings = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return DefaultTabController(
      length: 4,
      child: Scaffold(
        appBar: AppBar(
          title: Text(_household.name),
          bottom: TabBar(
            tabs: [
              Tab(text: l10n.tabRecipes),
              Tab(text: l10n.tabMembers),
              Tab(text: l10n.tabInvites),
              Tab(text: l10n.tabSettings),
            ],
          ),
        ),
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
            : TabBarView(
                children: [
                  RecipesTab(session: widget.session, household: _household),
                  _buildMembersTab(context),
                  _buildInvitesTab(context),
                  _buildSettingsTab(context),
                ],
              ),
      ),
    );
  }

  Widget _buildMembersTab(BuildContext context) {
    final theme = Theme.of(context);
    final members = _members ?? const [];

    return RefreshIndicator(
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
                    foregroundColor: theme.colorScheme.onPrimaryContainer,
                    child: Text(
                      member.displayName.isNotEmpty
                          ? member.displayName[0].toUpperCase()
                          : '?',
                    ),
                  ),
                  title: Text(member.displayName),
                  subtitle: Text('${member.roleLabel} · ${member.email}'),
                  trailing: _household.isOwner && !member.isOwner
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
          if (!_household.isOwner) ...[
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: _leaveHousehold,
              icon: const Icon(Icons.exit_to_app),
              label: const Text('Leave household'),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildInvitesTab(BuildContext context) {
    final theme = Theme.of(context);
    if (!_household.canInvite) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Text(
            'Only the household owner can invite people.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      );
    }

    final invites = _invitations ?? const [];

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Create invite link', style: theme.textTheme.titleMedium),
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
            color: theme.colorScheme.primaryContainer.withValues(alpha: 0.45),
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
                        ClipboardData(text: _latestInvitation!.shareLink),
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
                  trailing: _household.isOwner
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
    );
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

  Widget _buildSettingsTab(BuildContext context) {
    final theme = Theme.of(context);
    final editable = _household.isOwner;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        TextField(
          controller: _nameController,
          enabled: editable,
          decoration: const InputDecoration(labelText: 'Household name'),
        ),
        const SizedBox(height: 14),
        Card(
          clipBehavior: Clip.antiAlias,
          child: ListTile(
            leading: const Icon(Icons.schedule_outlined),
            title: const Text('Timezone'),
            subtitle: Text(_timezone),
            trailing: editable ? const Icon(Icons.chevron_right) : null,
            onTap: editable ? () => _pickTimezone(context) : null,
          ),
        ),
        const SizedBox(height: 16),
        Text('Tracking mode', style: theme.textTheme.titleSmall),
        const SizedBox(height: 8),
        SegmentedButton<String>(
          segments: const [
            ButtonSegment(value: 'plan_only', label: Text('Plan')),
            ButtonSegment(value: 'cook', label: Text('Cook')),
            ButtonSegment(value: 'optimizer', label: Text('Optimizer')),
          ],
          selected: {_trackingMode},
          onSelectionChanged: editable
              ? (selection) => setState(() => _trackingMode = selection.first)
              : null,
        ),
        const SizedBox(height: 12),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Allow members to invite'),
          subtitle: const Text(
            'Members can create invite links for new people.',
          ),
          value: _allowMemberInvites,
          onChanged: editable
              ? (value) => setState(() => _allowMemberInvites = value)
              : null,
        ),
        if (editable) ...[
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: _savingSettings ? null : _saveSettings,
            icon: _savingSettings
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.save_outlined),
            label: Text(_savingSettings ? 'Saving...' : 'Save settings'),
          ),
        ] else ...[
          const SizedBox(height: 12),
          Text(
            'Only the household owner can change settings.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ],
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
                    'Household timezone',
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    decoration: const InputDecoration(
                      hintText: 'Filter timezones',
                      prefixIcon: Icon(Icons.search),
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
                    subtitle: isDevice ? const Text('Device timezone') : null,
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
