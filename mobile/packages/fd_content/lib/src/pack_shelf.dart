import 'dart:convert';
import 'dart:developer';

import 'package:fd_application/fd_application.dart';
import 'package:fd_domain/fd_domain.dart';

import 'built_pack.dart';
import 'pack_source.dart';

// The packs installed on this device: the baseline from app assets plus any updates
// (Task 14). A new case opens with the newest pack this app can read; an old case keeps
// the version it opened with, which stays on the shelf (plan §3.2).
final class PackShelf {
  PackShelf(
    Iterable<BuiltPack> packs, {
    required String appVersion,
    this.language = 'bn',
  }) : _packs = {for (final p in packs) p.contentVersion: p} {
    final compatible = [
      for (final p in _packs.values)
        if (compareVersions(p.minAppVersion, appVersion) <= 0) p,
    ];
    if (compatible.isEmpty) {
      throw StateError('no installed pack works with app $appVersion');
    }
    active = compatible.reduce(
      (a, b) => compareVersions(a.version, b.version) >= 0 ? a : b,
    );
  }

  // The first source is the baseline that ships with the app: it must always parse, so
  // its error surfaces (the app can't run without a pack). Any other source is an
  // installed update a server bug could have staged badly; it is skipped, not fatal
  // (Task 14 review fix).
  static Future<PackShelf> open(
    List<PackSource> sources, {
    required String appVersion,
    String language = 'bn',
  }) async {
    final packs = <BuiltPack>[];
    for (final (i, source) in sources.indexed) {
      try {
        packs.add(
          BuiltPack.parse(
            jsonDecode(await source.readString('pack.json'))
                as Map<String, Object?>,
            source,
          ),
        );
      } catch (error) {
        if (i == 0) rethrow;
        log(
          'installed pack $i is unreadable, skipped: $error',
          name: 'fasol.content',
        );
      }
    }
    return PackShelf(packs, appVersion: appVersion, language: language);
  }

  final String language;
  late final BuiltPack active;
  final Map<String, BuiltPack> _packs;

  BuiltPack? byVersion(String contentVersion) => _packs[contentVersion];
}

final class PackAgronomyRules implements AgronomyRules {
  PackAgronomyRules(this._shelf);

  final PackShelf _shelf;

  @override
  String get activeVersion => _shelf.active.contentVersion;

  @override
  Future<CaseRules?> forVersion(String contentVersion) async =>
      _shelf.byVersion(contentVersion)?.rules;
}

final class PackCatalogue implements Catalogue {
  PackCatalogue(this._shelf);

  final PackShelf _shelf;

  @override
  String get activeVersion => _shelf.active.contentVersion;

  @override
  Future<PackCopy?> forVersion(String contentVersion) async =>
      _shelf.byVersion(contentVersion)?.copy(_shelf.language);
}
