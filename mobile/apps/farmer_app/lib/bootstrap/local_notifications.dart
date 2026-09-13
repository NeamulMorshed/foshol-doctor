import 'dart:async';

import 'package:fd_application/fd_application.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:fd_farmer_ui/fd_farmer_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:sentry_flutter/sentry_flutter.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

// What LocalNotifications needs from the plugin, so its own rules are testable.
abstract interface class NotificationsBackend {
  Future<void> initialize(void Function(String? payload) onTap);

  Future<void> cancelAll();

  Future<void> schedule({
    required int id,
    required DateTime at,
    required String title,
    required String body,
    required String payload,
  });

  Future<bool> enabled();

  Future<bool> request();

  Future<String?> launchPayload();
}

final class PluginNotificationsBackend implements NotificationsBackend {
  PluginNotificationsBackend({required String channelName})
    : _details = NotificationDetails(
        android: AndroidNotificationDetails(
          _channelId,
          channelName,
          importance: Importance.high,
          priority: Priority.high,
          icon: _icon,
        ),
      );

  static const _channelId = 'follow_ups';
  static const _icon = 'ic_stat_follow_up';

  final _plugin = FlutterLocalNotificationsPlugin();
  final NotificationDetails _details;

  // Asia/Dhaka is UTC+6 all year; FollowUpPolicy already chose each instant
  // (phase-2b decision P2b-11). The location only labels it.
  late final tz.Location _dhaka;

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  @override
  Future<void> initialize(void Function(String? payload) onTap) async {
    tz_data.initializeTimeZones();
    _dhaka = tz.getLocation('Asia/Dhaka');
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings(_icon),
      ),
      onDidReceiveNotificationResponse: (response) => onTap(response.payload),
    );
  }

  @override
  Future<void> cancelAll() => _plugin.cancelAll();

  @override
  Future<void> schedule({
    required int id,
    required DateTime at,
    required String title,
    required String body,
    required String payload,
  }) => _plugin.zonedSchedule(
    id: id,
    scheduledDate: tz.TZDateTime.from(at, _dhaka),
    notificationDetails: _details,
    // No exact-alarm permission: a reminder minutes late is fine (plan §3.2).
    androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
    title: title,
    body: body,
    payload: payload,
  );

  @override
  Future<bool> enabled() async =>
      await _android?.areNotificationsEnabled() ?? false;

  @override
  Future<bool> request() async =>
      await _android?.requestNotificationsPermission() ?? false;

  @override
  Future<String?> launchPayload() async {
    final details = await _plugin.getNotificationAppLaunchDetails();
    return details?.didNotificationLaunchApp == true
        ? details!.notificationResponse?.payload
        : null;
  }
}

// Follow-up notifications: the reminder port, the permission and the taps in one
// adapter. Nothing here throws to a caller: a phone that can't show a notification
// still has the Home card (F6, F9).
final class LocalNotifications
    implements ReminderScheduler, NotificationPermission, FollowUpTaps {
  LocalNotifications({
    required NotificationsBackend backend,
    required this.title,
    required this.body,
  }) : _backend = backend;

  final NotificationsBackend _backend;
  final String title;
  final String body;
  final _taps = StreamController<CaseId>.broadcast();
  Future<bool>? _ready;

  Future<bool> _init() {
    final ready = _ready ??= _guard('init', () {
      return _backend.initialize((payload) {
        if (payload != null && payload.isNotEmpty) _taps.add(CaseId(payload));
      });
    });
    return ready.then((ok) {
      // A failed init isn't kept for the process: the next call tries again.
      if (!ok && identical(_ready, ready)) _ready = null;
      return ok;
    });
  }

  @override
  Future<bool> replaceAll(List<FollowUpReminder> reminders) async {
    if (!await _init()) return false;
    return _guard('schedule', () async {
      await _backend.cancelAll();
      for (final r in reminders) {
        await _backend.schedule(
          id: r.notificationId,
          at: r.at,
          title: title,
          body: body,
          payload: r.caseId,
        );
      }
    });
  }

  @override
  Future<bool> granted() async =>
      await _init() && await _read(_backend.enabled);

  @override
  Future<bool> request() async =>
      await _init() && await _read(_backend.request);

  @override
  Stream<CaseId> get taps => _taps.stream;

  @override
  Future<CaseId?> launchedWith() async {
    if (!await _init()) return null;
    try {
      final payload = await _backend.launchPayload();
      return payload == null || payload.isEmpty ? null : CaseId(payload);
    } catch (e) {
      _report('launch details', e);
      return null;
    }
  }

  Future<bool> _guard(String what, Future<void> Function() action) async {
    try {
      await action();
      return true;
    } catch (e) {
      _report(what, e);
      return false;
    }
  }

  Future<bool> _read(Future<bool> Function() read) async {
    try {
      return await read();
    } catch (e) {
      _report('permission', e);
      return false;
    }
  }

  void _report(String what, Object error) {
    final reason = 'notifications: $what failed: $error';
    Sentry.captureMessage(reason, level: SentryLevel.warning);
    debugPrint(reason);
  }
}
