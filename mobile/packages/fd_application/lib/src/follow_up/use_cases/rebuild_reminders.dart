import 'package:fd_domain/fd_domain.dart';

import '../../cases/ports/case_event_store.dart';
import '../../shared/ports/clock.dart';
import '../ports/reminder_scheduler.dart';
import 'due_follow_ups.dart';

sealed class RemindersOutcome {
  const RemindersOutcome();
}

final class RemindersRebuilt extends RemindersOutcome {
  const RemindersRebuilt(this.count);

  final int count;
}

final class RemindersUnavailable extends RemindersOutcome {
  const RemindersUnavailable();
}

// Every follow-up notification, rebuilt from the events: on every app open, and after a
// treatment or an outcome (plan §3.2). One rebuild runs at a time, and each reads the
// events once it's its turn, so a slow earlier rebuild can't undo a later one (F7). Keep
// one instance per app: bootstrap makes it and the screens share it.
final class RebuildReminders {
  RebuildReminders({
    required this.store,
    required this.scheduler,
    required this.clock,
    this.codec = const EventCodec(),
  });

  final CaseEventStore store;
  final ReminderScheduler scheduler;
  final Clock clock;
  final EventCodec codec;
  Future<RemindersOutcome> _queue = Future.value(const RemindersRebuilt(0));

  Future<RemindersOutcome> call() => _queue = _queue.then((_) => _rebuild());

  Future<RemindersOutcome> _rebuild() async {
    final reminders = FollowUpPolicy.reminders(
      FollowUpPolicy.fromEvents(
        await store.eventsOfTypes(followUpEventTypes),
        codec: codec,
      ),
      clock.now(),
    );
    return await scheduler.replaceAll(reminders)
        ? RemindersRebuilt(reminders.length)
        : const RemindersUnavailable();
  }
}
