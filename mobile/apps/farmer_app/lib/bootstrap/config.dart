import 'package:flutter/services.dart';

// Build-time settings (phase-1b decisions P1b-16, P1b-19, P1b-20). Everything comes from
// the flavor and --dart-define; the defaults suit the dev flavor on an emulator.
abstract final class AppConfig {
  static final flavor = appFlavor ?? 'dev';
  static const appVersion = String.fromEnvironment(
    'FASOL_APP_VERSION',
    defaultValue: '0.1.0',
  );
  static const apiUrl = String.fromEnvironment(
    'FASOL_API_URL',
    defaultValue: 'http://10.0.2.2:8000',
  );
  static const tusUrl = String.fromEnvironment(
    'FASOL_TUS_URL',
    defaultValue: 'http://10.0.2.2:1080/v1/media/',
  );
  static const organizationId = String.fromEnvironment(
    'FASOL_ORG_ID',
    defaultValue: '01920000-0000-7000-8000-0000000000a1',
  );
  static const enrolmentCode = String.fromEnvironment('FASOL_ENROLMENT_CODE');
  static const sentryDsn = String.fromEnvironment('FASOL_SENTRY_DSN');

  // Play Integrity waits for A7/A13; a local backend accepts this fixed token, every
  // other environment refuses enrolment (Phase 1a: fail closed).
  static const integrityToken = String.fromEnvironment(
    'FASOL_INTEGRITY_TOKEN',
    defaultValue: 'local-dev',
  );

  // Base64 raw Ed25519 public key that signs this flavor's packs (Task 13). Empty: the
  // phone never downloads a pack update.
  static const packPublicKey = String.fromEnvironment('FASOL_PACK_PUBLIC_KEY');

  // Which model bootstrap runs (Task 4, plan §S1-4). Empty means the flavor's own
  // default; 'placeholder' forces the scripted placeholder even in dev/staging.
  static const model = String.fromEnvironment('FASOL_MODEL');

  // P1b-7: dev and staging may speak TTS placeholders; prod never does.
  static bool get speaksPlaceholders => flavor != 'prod';

  // P1b-13: every dev and staging result carries the "test model" marker.
  static bool get showsTestModel => flavor != 'prod';

  // prod never runs an ungated model (plan §S1-4); dev and staging may.
  static bool get allowsUngatedModel => flavor != 'prod';
}
