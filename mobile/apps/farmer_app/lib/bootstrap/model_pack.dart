import 'dart:convert';

import 'package:fd_application/fd_application.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:fd_inference/fd_inference.dart';
import 'package:flutter/services.dart';

// The bundled placeholder model pack (phase-1b decision P1b-13). Model v1 replaces it
// in Phase 4, with its calibration shipped in the same pack (plan §4.4).
Future<InstalledModel> loadPlaceholderModel(AssetBundle bundle) async {
  Future<Map<String, Object?>> json(String name) async =>
      jsonDecode(await bundle.loadString('assets/models/placeholder/$name'))
          as Map<String, Object?>;
  return InstalledModel(
    model: PlaceholderModel.fromJson(await json('model.json')),
    calibration: Calibration.fromJson(await json('calibration.json')),
  );
}
