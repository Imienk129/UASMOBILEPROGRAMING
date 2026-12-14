class AppConstants {
  static const String appName = 'OrmaConnect';
  static const String appTagline = 'Digital Student Organization Management';

  // Firestore Collections
  static const String colUsers = 'users';
  static const String colActivities = 'activities';
  static const String colTasks = 'tasks';
  static const String colAttendanceEvents = 'attendance_events';
  static const String colAttendanceRecords = 'attendance_records';
  static const String colAnnouncements = 'announcements';

  // Roles
  static const String roleKetua = 'ketua';
  static const String rolePengurus = 'pengurus';
  static const String roleAnggota = 'anggota';

  // Task Statuses
  static const String taskPending = 'pending';
  static const String taskInProgress = 'in_progress';
  static const String taskCompleted = 'completed';
  static const String taskCancelled = 'cancelled';

  // Task Priorities
  static const String priorityLow = 'low';
  static const String priorityMedium = 'medium';
  static const String priorityHigh = 'high';
  static const String priorityUrgent = 'urgent';

  // Activity Statuses
  static const String activityPlanned = 'planned';
  static const String activityOngoing = 'ongoing';
  static const String activityCompleted = 'completed';
  static const String activityCancelled = 'cancelled';
}
