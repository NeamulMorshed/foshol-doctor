// Asked when the first follow-up is scheduled, with one spoken sentence (flows §0.6;
// phase-2b decision P2b-14). farmer_app binds the notification plugin's own request.
abstract interface class NotificationPermission {
  Future<bool> granted();

  Future<bool> request();
}

// Until farmer_app binds one: never granted, so the Home card carries the follow-up (F6).
final class NoNotificationPermission implements NotificationPermission {
  const NoNotificationPermission();

  @override
  Future<bool> granted() async => false;

  @override
  Future<bool> request() async => false;
}
