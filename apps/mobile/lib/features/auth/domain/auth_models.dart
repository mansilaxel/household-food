class AuthUser {
  const AuthUser({
    required this.id,
    required this.email,
    required this.displayName,
    required this.createdAt,
  });

  factory AuthUser.fromJson(Map<String, dynamic> json) {
    return AuthUser(
      id: json['id'] as String,
      email: json['email'] as String,
      displayName: json['display_name'] as String,
      createdAt: json['created_at'] as String,
    );
  }

  final String id;
  final String email;
  final String displayName;
  final String createdAt;

  Map<String, dynamic> toJson() => {
    'id': id,
    'email': email,
    'display_name': displayName,
    'created_at': createdAt,
  };
}

class AuthSession {
  const AuthSession({
    required this.user,
    required this.accessToken,
    required this.refreshToken,
    required this.refreshExpiresAt,
  });

  factory AuthSession.fromAuthResponse(Map<String, dynamic> json) {
    return AuthSession(
      user: AuthUser.fromJson(json['user'] as Map<String, dynamic>),
      accessToken: json['access_token'] as String,
      refreshToken: json['refresh_token'] as String,
      refreshExpiresAt: json['refresh_expires_at'] as String,
    );
  }

  factory AuthSession.fromStorageJson(Map<String, dynamic> json) {
    return AuthSession(
      user: AuthUser.fromJson(json['user'] as Map<String, dynamic>),
      accessToken: json['access_token'] as String,
      refreshToken: json['refresh_token'] as String,
      refreshExpiresAt: json['refresh_expires_at'] as String,
    );
  }

  final AuthUser user;
  final String accessToken;
  final String refreshToken;
  final String refreshExpiresAt;

  AuthSession copyWith({AuthUser? user}) {
    return AuthSession(
      user: user ?? this.user,
      accessToken: accessToken,
      refreshToken: refreshToken,
      refreshExpiresAt: refreshExpiresAt,
    );
  }

  Map<String, dynamic> toStorageJson() => {
    'user': user.toJson(),
    'access_token': accessToken,
    'refresh_token': refreshToken,
    'refresh_expires_at': refreshExpiresAt,
  };
}
