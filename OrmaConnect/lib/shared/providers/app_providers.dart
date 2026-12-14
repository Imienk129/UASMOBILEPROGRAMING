import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:organa/shared/models/user_model.dart';
import 'package:organa/shared/models/activity_model.dart';
import 'package:organa/shared/models/task_model.dart';
import 'package:organa/shared/models/attendance_model.dart';
import 'package:organa/shared/models/announcement_model.dart';

import 'package:organa/shared/repositories/auth_repository.dart';
import 'package:organa/shared/repositories/activity_repository.dart';
import 'package:organa/shared/repositories/task_repository.dart';
import 'package:organa/shared/repositories/member_repository.dart';
import 'package:organa/shared/repositories/attendance_repository.dart';
import 'package:organa/shared/repositories/announcement_repository.dart';

// Firebase singletons
final firebaseAuthProvider = Provider<FirebaseAuth>((ref) => FirebaseAuth.instance);
final firestoreProvider = Provider<FirebaseFirestore>((ref) => FirebaseFirestore.instance);
final cloudFunctionsProvider = Provider<FirebaseFunctions>((ref) => FirebaseFunctions.instance);

// Repositories
final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepository(
    auth: ref.watch(firebaseAuthProvider),
    firestore: ref.watch(firestoreProvider),
  );
});

final activityRepositoryProvider = Provider<ActivityRepository>((ref) {
  return ActivityRepository(firestore: ref.watch(firestoreProvider));
});

final taskRepositoryProvider = Provider<TaskRepository>((ref) {
  return TaskRepository(firestore: ref.watch(firestoreProvider));
});

final memberRepositoryProvider = Provider<MemberRepository>((ref) {
  return MemberRepository(firestore: ref.watch(firestoreProvider));
});

final attendanceRepositoryProvider = Provider<AttendanceRepository>((ref) {
  return AttendanceRepository(firestore: ref.watch(firestoreProvider));
});

final announcementRepositoryProvider = Provider<AnnouncementRepository>((ref) {
  return AnnouncementRepository(firestore: ref.watch(firestoreProvider));
});

// Auth state stream
final authStateProvider = StreamProvider<User?>((ref) {
  return ref.watch(authRepositoryProvider).authStateChanges;
});

// Current user profile stream
final currentUserProfileProvider = StreamProvider<UserModel?>((ref) {
  final authUser = ref.watch(authStateProvider).value;
  if (authUser == null) return Stream.value(null);
  return ref.watch(authRepositoryProvider).streamUserProfile(authUser.uid);
});

// Data streams
final activitiesStreamProvider = StreamProvider<List<ActivityModel>>((ref) {
  return ref.watch(activityRepositoryProvider).streamActivities();
});

final allTasksStreamProvider = StreamProvider<List<TaskModel>>((ref) {
  return ref.watch(taskRepositoryProvider).streamAllTasks();
});

final userTasksStreamProvider = StreamProvider<List<TaskModel>>((ref) {
  final authUser = ref.watch(authStateProvider).value;
  if (authUser == null) return Stream.value([]);
  return ref.watch(taskRepositoryProvider).streamTasksForUser(authUser.uid);
});

final membersStreamProvider = StreamProvider<List<UserModel>>((ref) {
  return ref.watch(memberRepositoryProvider).streamAllMembers();
});

final activeMembersStreamProvider = StreamProvider<List<UserModel>>((ref) {
  return ref.watch(memberRepositoryProvider).streamActiveMembers();
});

final activeAttendanceEventsProvider = StreamProvider<List<AttendanceEventModel>>((ref) {
  return ref.watch(attendanceRepositoryProvider).streamActiveEvents();
});

final userAttendanceRecordsProvider = StreamProvider<List<AttendanceRecordModel>>((ref) {
  final authUser = ref.watch(authStateProvider).value;
  if (authUser == null) return Stream.value([]);
  return ref.watch(attendanceRepositoryProvider).streamRecordsForUser(authUser.uid);
});

final announcementsStreamProvider = StreamProvider<List<AnnouncementModel>>((ref) {
  return ref.watch(announcementRepositoryProvider).streamAnnouncements();
});
