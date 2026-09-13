import 'dart:typed_data';

import 'package:fd_domain/fd_domain.dart';

import '../cases/ports/case_event_store.dart';
import '../content/ports/agronomy_rules.dart';
import '../content/ports/catalogue.dart';
import '../content/ports/content_updates.dart';
import '../content/ports/pack_installer.dart';
import '../diagnosis/ports/model_registry.dart';
import '../follow_up/ports/reminder_scheduler.dart';
import '../profiles/ports/profile_store.dart';
import '../shared/ports/clock.dart';
import '../shared/ports/id_generator.dart';
import '../sync/ports/device_enrolment.dart';
import '../sync/ports/event_outbox.dart';
import '../sync/ports/media_queue.dart';
import '../sync/ports/pull_gateway.dart';
import '../sync/ports/pulled_event_store.dart';
import '../sync/ports/sync_backlog.dart';
import '../sync/ports/sync_gateway.dart';

// The event store and its sync outbox in one, as the drift adapter will be (plan §3.2).
final class InMemoryCaseEventStore
    implements
        CaseEventStore,
        EventOutbox,
        PulledEventStore,
        MediaQueue,
        SyncBacklog {
  // `now` lets a test move time past a deferred event's retry time.
  InMemoryCaseEventStore({DateTime Function()? now})
    : _now = now ?? DateTime.now;

  final DateTime Function() _now;
  final _events = <CaseEvent>[];
  final _serverSeqs = <EventId, int>{};
  final _deadLettered = <RejectedEvent>[];
  final _retryAfter = <EventId, DateTime>{};
  var _deviceSeq = 0;

  List<CaseEvent> get all => List.unmodifiable(_events);

  List<RejectedEvent> get deadLettered => List.unmodifiable(_deadLettered);

  int? serverSeqOf(EventId eventId) => _serverSeqs[eventId];

  @override
  Future<List<CaseEvent>> eventsFor(CaseId caseId) async => orderForProjection(
    [
      for (final e in _events)
        if (e.caseId == caseId) e,
    ],
    (e) => EventOrderKey(
      eventId: e.eventId,
      deviceSeq: e.deviceSeq,
      serverSeq: _serverSeqs[e.eventId],
    ),
  );

  @override
  Future<List<CaseEvent>> eventsOfTypes(Set<CaseEventType> types) async =>
      orderForProjection(
        [
          for (final e in _events)
            if (types.contains(e.type)) e,
        ],
        (e) => EventOrderKey(
          eventId: e.eventId,
          deviceSeq: e.deviceSeq,
          serverSeq: _serverSeqs[e.eventId],
        ),
      );

  @override
  Future<List<CaseEvent>> append(List<EventDraft> drafts) async {
    final events = [
      for (final draft in drafts) draft.toEvent(deviceSeq: ++_deviceSeq),
    ];
    _events.addAll(events);
    for (final (i, draft) in drafts.indexed) {
      if (draft.mediaPath case final path?) {
        _media[events[i].eventId] = (
          path: path,
          uploadUrl: null,
          state: 'pending',
        );
      }
    }
    return events;
  }

  // Insertion order is queue order.
  final _media = <EventId, ({String path, Uri? uploadUrl, String state})>{};

  @override
  Future<List<PendingMedia>> pendingMedia({required int limit}) async => [
    for (final MapEntry(key: id, value: m) in _media.entries)
      if (m.state == 'pending')
        PendingMedia(evidenceId: id, path: m.path, uploadUrl: m.uploadUrl),
  ].take(limit).toList();

  @override
  Future<void> rememberUploadUrl(EventId evidenceId, Uri uploadUrl) async {
    final m = _media[evidenceId]!;
    _media[evidenceId] = (path: m.path, uploadUrl: uploadUrl, state: m.state);
  }

  @override
  Future<void> markUploaded(EventId evidenceId) async =>
      _setState(evidenceId, 'uploaded');

  @override
  Future<void> markMissing(EventId evidenceId) async =>
      _setState(evidenceId, 'missing');

  @override
  Future<int> purgeUploadedFiles() async {
    final uploaded = [
      for (final MapEntry(key: id, value: m) in _media.entries)
        if (m.state == 'uploaded') id,
    ];
    for (final id in uploaded) {
      _setState(id, 'purged');
    }
    return uploaded.length;
  }

  void _setState(EventId evidenceId, String state) {
    final m = _media[evidenceId]!;
    _media[evidenceId] = (path: m.path, uploadUrl: m.uploadUrl, state: state);
  }

  @override
  Future<List<CaseEvent>> pending({required int limit}) async {
    final dead = {for (final r in _deadLettered) r.eventId};
    final now = _now();
    return [
      for (final e in _events)
        if (!_serverSeqs.containsKey(e.eventId) &&
            !dead.contains(e.eventId) &&
            !(_retryAfter[e.eventId]?.isAfter(now) ?? false))
          e,
    ].take(limit).toList();
  }

  @override
  Future<void> markAccepted(List<AcceptedEvent> accepted) async {
    for (final a in accepted) {
      _serverSeqs[a.eventId] = a.serverSeq;
    }
  }

  @override
  Future<void> deadLetter(List<RejectedEvent> rejected) async {
    _deadLettered.addAll(rejected);
  }

  @override
  Future<void> defer(List<RejectedEvent> rejected, Duration delay) async {
    final until = _now().add(delay);
    for (final r in rejected) {
      _retryAfter[r.eventId] = until;
    }
  }

  final _raw = <int, PulledEvent>{};
  var _pullCursor = 0;

  @override
  Future<int> pullCursor() async => _pullCursor;

  @override
  Future<void> applyPage({
    required List<(CaseEvent, int)> events,
    required List<PulledEvent> raw,
    required int nextCursor,
  }) async {
    _storePulled(events);
    for (final r in raw) {
      _raw[r.serverSeq] = r;
    }
    _pullCursor = nextCursor;
  }

  @override
  Future<List<PulledEvent>> rawEvents() async => [
    for (final seq in _raw.keys.toList()..sort()) _raw[seq]!,
  ];

  @override
  Future<void> promoteRaw(List<(CaseEvent, int)> events) async {
    _storePulled(events);
    for (final (_, seq) in events) {
      _raw.remove(seq);
    }
  }

  void _storePulled(List<(CaseEvent, int)> events) {
    for (final (event, serverSeq) in events) {
      if (!_events.any((e) => e.eventId == event.eventId)) _events.add(event);
      _serverSeqs[event.eventId] = serverSeq;
    }
  }

  // A deferred event is still unsent, so it counts, as in the drift adapter.
  @override
  Future<int> waiting() async {
    final dead = {for (final r in _deadLettered) r.eventId};
    final unsent = _events.where(
      (e) => !_serverSeqs.containsKey(e.eventId) && !dead.contains(e.eventId),
    );
    return unsent.length + (await pendingMedia(limit: 1 << 30)).length;
  }
}

final class FakeAgronomyRules implements AgronomyRules {
  FakeAgronomyRules({required this.activeVersion, required this.packs});

  @override
  String activeVersion;
  final Map<String, CaseRules> packs;

  @override
  Future<CaseRules?> forVersion(String contentVersion) async =>
      packs[contentVersion];
}

final class FakeCatalogue implements Catalogue {
  FakeCatalogue(this.copy);

  final PackCopy copy;

  @override
  String get activeVersion => copy.contentVersion;

  @override
  Future<PackCopy?> forVersion(String contentVersion) async =>
      contentVersion == copy.contentVersion ? copy : null;
}

final class InMemoryModelRegistry implements ModelRegistry {
  InMemoryModelRegistry({required this.activeVersion, required this.installed});

  @override
  String activeVersion;
  final Map<String, InstalledModel> installed;

  @override
  Future<InstalledModel?> forVersion(String modelVersion) async =>
      installed[modelVersion];
}

final class FixedClock implements Clock {
  FixedClock(this.time);

  final DateTime time;

  @override
  DateTime now() => time;
}

final class SequentialIds implements IdGenerator {
  var _next = 0;

  String _uuid() =>
      '01920000-0000-7000-8000-${(++_next).toString().padLeft(12, '0')}';

  @override
  EventId newEventId() => EventId(_uuid());

  @override
  CaseId newCaseId() => CaseId(_uuid());

  @override
  ProfileId newProfileId() => ProfileId(_uuid());

  @override
  FieldId newFieldId() => FieldId(_uuid());
}

final class InMemoryProfileStore implements ProfileStore {
  final _profiles = <ProfileId, FarmerProfile>{};
  final _fields = <FieldRecord>[];
  ProfileId? _active;

  @override
  Future<FarmerProfile?> activeProfile() async =>
      _active == null ? null : _profiles[_active];

  @override
  Future<void> saveActive(FarmerProfile profile) async {
    _profiles[profile.id] = profile;
    _active = profile.id;
  }

  @override
  Future<FieldRecord?> firstField(ProfileId profileId) async {
    for (final field in _fields) {
      if (field.profileId == profileId) return field;
    }
    return null;
  }

  @override
  Future<void> saveField(FieldRecord field) async => _fields.add(field);
}

final class FakeDeviceEnrolment implements DeviceEnrolment {
  FakeDeviceEnrolment({
    this.enrolled = false,
    this.refuse,
    this.offline = false,
    this.crash,
    this.isEnrolledError,
  });

  bool enrolled;
  final String? refuse;
  final bool offline;

  // Something neither EnrolmentRefused nor SyncFailure — a Keystore failure, say
  // (Task 11 review finding 2).
  final Object? crash;

  // Set to make isEnrolled() throw, as a sealed secret it can't open would.
  final Object? isEnrolledError;

  final codes = <String>[];

  @override
  Future<bool> isEnrolled() async {
    if (isEnrolledError case final error?) throw error;
    return enrolled;
  }

  @override
  Future<void> enrol(String code) async {
    codes.add(code);
    if (crash case final error?) throw error;
    if (offline) throw const SyncFailure('offline');
    if (refuse case final reason?) throw EnrolmentRefused(reason);
    enrolled = true;
  }
}

final class FakeContentUpdates implements ContentUpdates {
  FakeContentUpdates({this.offer, this.files = const {}, this.offline = false});

  PackOffer? offer;
  final Map<String, Uint8List> files;
  final bool offline;
  final downloaded = <String>[];

  @override
  Future<PackOffer?> latest({required String appVersion}) async {
    if (offline) throw const SyncFailure('offline');
    return offer;
  }

  @override
  Future<Uint8List> file(String sha256) async {
    if (offline) throw const SyncFailure('offline');
    downloaded.add(sha256);
    return files[sha256]!;
  }
}

// The real signature and hash checks are fd_content's; these flags stand in for them.
final class InMemoryPackInstaller implements PackInstaller {
  InMemoryPackInstaller({
    this.trusts = true,
    this.rejectsFiles = false,
    this.diskFails = false,
  });

  final bool trusts;
  final bool rejectsFiles;

  // Stands in for a FileSystemException the real installer would throw as a
  // SyncFailure (Task 14 review fix).
  final bool diskFails;

  // Content version → path → bytes.
  final installed = <String, Map<String, Uint8List>>{};
  final _staged = <String, Map<String, Uint8List>>{};

  @override
  Future<VerifiedManifest?> verify(PackOffer offer) async =>
      trusts ? VerifiedManifest.parse(offer.manifest) : null;

  @override
  Future<bool> isInstalled(String contentVersion) async =>
      installed.containsKey(contentVersion);

  @override
  Future<bool> reuse(String contentVersion, PackFile file) async {
    if (diskFails) throw const SyncFailure('disk full');
    if (!file.path.startsWith('audio/') && !file.path.startsWith('images/')) {
      return false;
    }
    for (final pack in installed.values) {
      if (pack[file.path] case final bytes?) {
        (_staged[contentVersion] ??= {})[file.path] = bytes;
        return true;
      }
    }
    return false;
  }

  @override
  Future<bool> put(
    String contentVersion,
    PackFile file,
    Uint8List bytes,
  ) async {
    if (diskFails) throw const SyncFailure('disk full');
    if (rejectsFiles || bytes.length != file.size) return false;
    (_staged[contentVersion] ??= {})[file.path] = bytes;
    return true;
  }

  @override
  Future<void> commit(String contentVersion, PackOffer offer) async {
    if (diskFails) throw const SyncFailure('disk full');
    installed[contentVersion] = _staged.remove(contentVersion) ?? {};
  }
}

final class FakeReminderScheduler implements ReminderScheduler {
  FakeReminderScheduler({this.fails = false});

  bool fails;
  final scheduled = <FollowUpReminder>[];
  var calls = 0;

  @override
  Future<bool> replaceAll(List<FollowUpReminder> reminders) async {
    calls++;
    if (fails) return false;
    scheduled
      ..clear()
      ..addAll(reminders);
    return true;
  }
}
