import 'package:fd_domain/fd_domain.dart';

final class DeviceTokens {
  const DeviceTokens({
    required this.organizationId,
    required this.accessToken,
    required this.accessExpiresAt,
    required this.refreshToken,
    required this.refreshExpiresAt,
  });

  // contracts/identity/v1/token-response.schema.json
  factory DeviceTokens.fromJson(Map<String, Object?> json) => DeviceTokens(
    organizationId: OrganizationId(json['organization_id']! as String),
    accessToken: json['access_token']! as String,
    accessExpiresAt: DateTime.parse(json['access_expires_at']! as String),
    refreshToken: json['refresh_token']! as String,
    refreshExpiresAt: DateTime.parse(json['refresh_expires_at']! as String),
  );

  final OrganizationId organizationId;
  final String accessToken;
  final DateTime accessExpiresAt;
  final String refreshToken;
  final DateTime refreshExpiresAt;

  Map<String, Object?> toJson() => {
    'organization_id': organizationId,
    'access_token': accessToken,
    'access_expires_at': accessExpiresAt.toUtc().toIso8601String(),
    'refresh_token': refreshToken,
    'refresh_expires_at': refreshExpiresAt.toUtc().toIso8601String(),
  };
}

// Where the token pair lives. On Android, encrypted storage in farmer_app (Phase 1b).
abstract interface class CredentialStore {
  Future<DeviceTokens?> read();

  Future<void> write(DeviceTokens tokens);

  Future<void> clear();
}

final class InMemoryCredentialStore implements CredentialStore {
  DeviceTokens? _tokens;

  @override
  Future<DeviceTokens?> read() async => _tokens;

  @override
  Future<void> write(DeviceTokens tokens) async => _tokens = tokens;

  @override
  Future<void> clear() async => _tokens = null;
}
