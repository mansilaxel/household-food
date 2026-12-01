import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../domain/household_models.dart';

class HouseholdRepository {
  const HouseholdRepository(this._api);

  final ApiClient _api;

  Future<List<Household>> list(String accessToken) async {
    final body = await _api.get('/api/v1/households', accessToken: accessToken);
    final rows = body as List<dynamic>;
    return rows
        .map((row) => Household.fromJson(row as Map<String, dynamic>))
        .toList();
  }

  Future<Household> create(
    String accessToken,
    String name, {
    String? timezone,
  }) async {
    final body = await _api.post(
      '/api/v1/households',
      body: {
        'name': name,
        if (timezone != null && timezone.isNotEmpty) 'timezone': timezone,
      },
      accessToken: accessToken,
    );
    return Household.fromJson(body as Map<String, dynamic>);
  }

  Future<Household> update(
    String accessToken,
    String householdId, {
    String? name,
    String? timezone,
    String? trackingMode,
    bool? allowMemberInvites,
  }) async {
    final payload = <String, dynamic>{};
    if (name != null) payload['name'] = name;
    if (timezone != null) payload['timezone'] = timezone;
    if (trackingMode != null) payload['tracking_mode'] = trackingMode;
    if (allowMemberInvites != null) {
      payload['allow_member_invites'] = allowMemberInvites;
    }

    final body = await _api.patch(
      '/api/v1/households/$householdId',
      body: payload,
      accessToken: accessToken,
    );
    return Household.fromJson(body as Map<String, dynamic>);
  }

  Future<List<HouseholdMember>> listMembers(
    String accessToken,
    String householdId,
  ) async {
    final body = await _api.get(
      '/api/v1/households/$householdId/members',
      accessToken: accessToken,
    );
    final rows = body as List<dynamic>;
    return rows
        .map((row) => HouseholdMember.fromJson(row as Map<String, dynamic>))
        .toList();
  }

  Future<HouseholdMember> changeMemberRole(
    String accessToken,
    String householdId,
    String userId,
    String role,
  ) async {
    final body = await _api.patch(
      '/api/v1/households/$householdId/members/$userId',
      body: {'role': role},
      accessToken: accessToken,
    );
    return HouseholdMember.fromJson(body as Map<String, dynamic>);
  }

  Future<void> removeMember(
    String accessToken,
    String householdId,
    String userId,
  ) async {
    await _api.delete(
      '/api/v1/households/$householdId/members/$userId',
      accessToken: accessToken,
    );
  }

  Future<void> leave(String accessToken, String householdId) async {
    await _api.delete(
      '/api/v1/households/$householdId/membership',
      accessToken: accessToken,
    );
  }

  Future<void> transferOwnership(
    String accessToken,
    String householdId,
    String targetUserId,
  ) async {
    await _api.post(
      '/api/v1/households/$householdId/ownership',
      body: {'user_id': targetUserId},
      accessToken: accessToken,
    );
  }

  Future<List<PendingInvitation>> listInvitations(
    String accessToken,
    String householdId,
  ) async {
    final body = await _api.get(
      '/api/v1/households/$householdId/invitations',
      accessToken: accessToken,
    );
    final rows = body as List<dynamic>;
    return rows
        .map((row) => PendingInvitation.fromJson(row as Map<String, dynamic>))
        .toList();
  }

  Future<CreatedInvitation> createInvitation(
    String accessToken,
    String householdId,
    String role,
  ) async {
    final body = await _api.post(
      '/api/v1/households/$householdId/invitations',
      body: {'role': role},
      accessToken: accessToken,
    );
    return CreatedInvitation.fromJson(body as Map<String, dynamic>);
  }

  Future<void> revokeInvitation(
    String accessToken,
    String householdId,
    String invitationId,
  ) async {
    await _api.delete(
      '/api/v1/households/$householdId/invitations/$invitationId',
      accessToken: accessToken,
    );
  }

  Future<Household> acceptInvitation(String accessToken, String token) async {
    final cleaned = token.trim().replaceFirst('flourish://invite/', '');
    final body = await _api.post(
      '/api/v1/invitations/accept',
      body: {'token': cleaned},
      accessToken: accessToken,
    );
    return Household.fromJson(
      (body as Map<String, dynamic>)['household'] as Map<String, dynamic>,
    );
  }
}

final householdRepositoryProvider = Provider<HouseholdRepository>(
  (ref) => HouseholdRepository(ref.watch(apiClientProvider)),
);
