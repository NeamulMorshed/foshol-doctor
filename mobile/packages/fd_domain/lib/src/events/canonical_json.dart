import 'dart:convert';

import 'package:crypto/crypto.dart';

String canonicalJson(Object? value) => jsonEncode(_sorted(value));

String canonicalSha256(Map<String, Object?> payload) =>
    sha256.convert(utf8.encode(canonicalJson(payload))).toString();

Object? _sorted(Object? value) => switch (value) {
  Map() => {
    for (final key in value.keys.cast<String>().toList()..sort())
      key: _sorted(value[key]),
  },
  List() => [for (final item in value) _sorted(item)],
  _ => value,
};
