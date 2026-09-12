import '../events/case_event.dart';
import '../events/case_payload.dart';
import '../events/event_codec.dart';
import '../ids.dart';
import 'calendar.dart';

// One case's follow-up, as its events say it stands.
final class FollowUpCase {
  const FollowUpCase({
    required this.caseId,
    required this.profileId,
    required this.treatmentId,
    required this.dueOn,
    required this.contentVersion,
    this.answered = false,
    this.closed = false,
  });

  final CaseId caseId;
  final ProfileId profileId;
  final String treatmentId;

  // The Asia/Dhaka calendar date, as a UTC midnight.
  final DateTime dueOn;

  // The pack the case opened with: the follow-up speaks from it (F4).
  final String contentVersion;
  final bool answered;
  final bool closed;

  bool get open => !answered && !closed;
}

final class FollowUpReminder {
  const FollowUpReminder({
    required this.caseId,
    required this.notificationId,
    required this.at,
  });

  final CaseId caseId;
  final int notificationId;
  final DateTime at;

  @override
  bool operator ==(Object other) =>
      other is FollowUpReminder &&
      other.caseId == caseId &&
      other.notificationId == notificationId &&
      other.at == at;

  @override
  int get hashCode => Object.hash(caseId, notificationId, at);

  @override
  String toString() => 'FollowUpReminder($caseId #$notificationId at $at)';
}

// When a follow-up is due, and when to remind: 09:00 in Dhaka on the due day, one
// reminder two days later, then quiet (PRD §10.10; phase-2b P2b-11). Reminders are a
// projection of the events, rebuilt on every app open (plan §3.2).
abstract final class FollowUpPolicy {
  static const notifyHour = 9;
  static const reminderAfterDays = 2;

  static List<FollowUpCase> fromEvents(
    Iterable<CaseEvent> events, {
    EventCodec codec = const EventCodec(),
  }) {
    final byCase = <CaseId, List<CaseEvent>>{};
    for (final event in events) {
      (byCase[event.caseId] ??= []).add(event);
    }
    return [
      for (final MapEntry(key: caseId, value: caseEvents) in byCase.entries)
        if (_case(caseId, caseEvents, codec) case final followUp?) followUp,
    ]..sort(_byDueDate);
  }

  // Unanswered follow-ups whose day has come: the Home card (flows §10). They stay until
  // answered, even after the reminders go quiet.
  static List<FollowUpCase> due(Iterable<FollowUpCase> cases, DateTime now) {
    final today = dhakaDate(now);
    return [
      for (final c in cases)
        if (c.open && !c.dueOn.isAfter(today)) c,
    ]..sort(_byDueDate);
  }

  // What to schedule now: the due-day notification and its one reminder, each only
  // while it's still ahead (F5).
  static List<FollowUpReminder> reminders(
    Iterable<FollowUpCase> cases,
    DateTime now,
  ) => [
    for (final c in cases)
      if (c.open)
        for (final (n, days) in const [(0, 0), (1, reminderAfterDays)])
          if (_at(c.dueOn, days) case final at when at.isAfter(now))
            FollowUpReminder(
              caseId: c.caseId,
              notificationId: notificationId(c.caseId, n),
              at: at,
            ),
  ];

  // The same number for the same case every run, so a rebuild replaces a case's
  // notifications rather than adding to them (F7). FNV-1a over the case id; two per case.
  static int notificationId(CaseId caseId, int n) {
    var hash = 0x811c9dc5;
    for (final unit in caseId.codeUnits) {
      hash ^= unit;
      hash = (hash * 0x01000193) & 0xffffffff;
    }
    return (hash & 0x3fffffff) * 2 + n;
  }

  static DateTime _at(DateTime dueOn, int days) => DateTime.utc(
    dueOn.year,
    dueOn.month,
    dueOn.day + days,
    notifyHour,
  ).subtract(dhakaOffset);

  static int _byDueDate(FollowUpCase a, FollowUpCase b) =>
      a.dueOn.compareTo(b.dueOn);

  static FollowUpCase? _case(
    CaseId caseId,
    List<CaseEvent> events,
    EventCodec codec,
  ) {
    FollowUpScheduled? scheduled;
    CaseEvent? scheduledEvent;
    var answered = false;
    var closed = false;
    for (final event in events) {
      switch (codec.decode(event)) {
        case final FollowUpScheduled payload:
          scheduled = payload;
          scheduledEvent = event;
        case OutcomeRecorded():
          answered = true;
        case CaseClosed():
          closed = true;
        default:
          break;
      }
    }
    if (scheduled == null || scheduledEvent == null) return null;
    return FollowUpCase(
      caseId: caseId,
      profileId: scheduledEvent.profileId,
      treatmentId: scheduled.treatmentId,
      dueOn: scheduled.dueOn,
      contentVersion: scheduledEvent.contentVersion,
      answered: answered,
      closed: closed,
    );
  }
}
