import 'package:fd_domain/fd_domain.dart';

// The phone's follow-up notifications (plan §3.2). farmer_app binds local
// notifications. A platform failure comes back as false, never as a throw (F9).
abstract interface class ReminderScheduler {
  // Replaces every scheduled follow-up notification with these.
  Future<bool> replaceAll(List<FollowUpReminder> reminders);
}
