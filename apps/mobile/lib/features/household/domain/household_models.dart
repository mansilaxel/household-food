class Household {
  const Household({
    required this.id,
    required this.name,
    required this.timezone,
    required this.trackingMode,
    required this.allowMemberInvites,
    required this.role,
    required this.createdAt,
  });

  factory Household.fromJson(Map<String, dynamic> json) {
    return Household(
      id: json['id'] as String,
      name: json['name'] as String,
      timezone: json['timezone'] as String,
      trackingMode: json['tracking_mode'] as String,
      allowMemberInvites: json['allow_member_invites'] as bool,
      role: json['role'] as String,
      createdAt: json['created_at'] as String,
    );
  }

  final String id;
  final String name;
  final String timezone;
  final String trackingMode;
  final bool allowMemberInvites;
  final String role;
  final String createdAt;

  bool get isOwner => role == 'owner';

  bool get canInvite => isOwner || (role == 'member' && allowMemberInvites);

  String get trackingLabel => switch (trackingMode) {
    'cook' => 'Cook mode',
    'optimizer' => 'Optimizer mode',
    _ => 'Plan only',
  };

  String get roleLabel => switch (role) {
    'owner' => 'Owner',
    'member' => 'Member',
    _ => 'Restricted',
  };
}

class HouseholdMember {
  const HouseholdMember({
    required this.userId,
    required this.email,
    required this.displayName,
    required this.role,
    required this.joinedAt,
  });

  factory HouseholdMember.fromJson(Map<String, dynamic> json) {
    return HouseholdMember(
      userId: json['user_id'] as String,
      email: json['email'] as String,
      displayName: json['display_name'] as String,
      role: json['role'] as String,
      joinedAt: json['joined_at'] as String,
    );
  }

  final String userId;
  final String email;
  final String displayName;
  final String role;
  final String joinedAt;

  bool get isOwner => role == 'owner';

  String get roleLabel => switch (role) {
    'owner' => 'Owner',
    'member' => 'Member',
    _ => 'Restricted',
  };
}

class CreatedInvitation {
  const CreatedInvitation({
    required this.id,
    required this.token,
    required this.role,
    required this.expiresAt,
  });

  factory CreatedInvitation.fromJson(Map<String, dynamic> json) {
    return CreatedInvitation(
      id: json['id'] as String,
      token: json['token'] as String,
      role: json['role'] as String,
      expiresAt: json['expires_at'] as String,
    );
  }

  final String id;
  final String token;
  final String role;
  final String expiresAt;

  String get shareLink => 'flourish://invite/$token';
}

class PendingInvitation {
  const PendingInvitation({
    required this.id,
    required this.role,
    required this.createdAt,
    required this.expiresAt,
  });

  factory PendingInvitation.fromJson(Map<String, dynamic> json) {
    return PendingInvitation(
      id: json['id'] as String,
      role: json['role'] as String,
      createdAt: json['created_at'] as String,
      expiresAt: json['expires_at'] as String,
    );
  }

  final String id;
  final String role;
  final String createdAt;
  final String expiresAt;

  String get roleLabel => switch (role) {
    'member' => 'Member',
    _ => 'Restricted',
  };
}
