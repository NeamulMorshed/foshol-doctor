import 'dart:convert';
import 'dart:io';

import 'package:fd_data/fd_data.dart';
import 'package:test/test.dart';

void main() {
  test('a token pair survives a JSON round trip', () {
    final json =
        jsonDecode(
              File(
                '../../../contracts/fixtures/v1/token-response/valid/issued.json',
              ).readAsStringSync(),
            )
            as Map<String, Object?>;
    final tokens = DeviceTokens.fromJson(json);

    final again = DeviceTokens.fromJson(tokens.toJson());

    expect(
      (again.organizationId, again.accessToken, again.refreshToken),
      (tokens.organizationId, tokens.accessToken, tokens.refreshToken),
    );
    expect(again.accessExpiresAt, tokens.accessExpiresAt);
    expect(again.refreshExpiresAt, tokens.refreshExpiresAt);
  });
}
