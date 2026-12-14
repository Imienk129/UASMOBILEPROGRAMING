import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:organa/shared/models/activity_model.dart';
import 'package:organa/shared/models/attendance_model.dart';
import 'package:organa/shared/models/task_model.dart';
import 'package:organa/shared/providers/app_providers.dart';

import 'package:organa/features/authentication/presentation/splash_screen.dart';
import 'package:organa/features/authentication/presentation/login_screen.dart';
import 'package:organa/features/authentication/presentation/forgot_password_screen.dart';
import 'package:organa/features/authentication/presentation/account_problem_screen.dart';

import 'package:organa/features/dashboard/presentation/ketua_dashboard_screen.dart';
import 'package:organa/features/dashboard/presentation/pengurus_dashboard_screen.dart';
import 'package:organa/features/dashboard/presentation/anggota_dashboard_screen.dart';

import 'package:organa/features/activities/presentation/activity_list_screen.dart';
import 'package:organa/features/activities/presentation/activity_detail_screen.dart';
import 'package:organa/features/activities/presentation/activity_form_screen.dart';

import 'package:organa/features/tasks/presentation/task_list_screen.dart';
import 'package:organa/features/tasks/presentation/task_detail_screen.dart';
import 'package:organa/features/tasks/presentation/task_form_screen.dart';

import 'package:organa/features/members/presentation/member_list_screen.dart';
import 'package:organa/features/members/presentation/member_detail_screen.dart';

import 'package:organa/features/account_management/presentation/manage_accounts_screen.dart';
import 'package:organa/features/account_management/presentation/create_account_screen.dart';

import 'package:organa/features/attendance/presentation/attendance_events_screen.dart';
import 'package:organa/features/attendance/presentation/create_attendance_event_screen.dart';
import 'package:organa/features/attendance/presentation/display_qr_screen.dart';
import 'package:organa/features/attendance/presentation/scan_qr_screen.dart';
import 'package:organa/features/attendance/presentation/attendance_records_screen.dart';

import 'package:organa/features/profile/presentation/profile_screen.dart';
import 'package:organa/features/profile/presentation/change_password_screen.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  final authState = ref.watch(authStateProvider);
  final userProfile = ref.watch(currentUserProfileProvider);

  return GoRouter(
    initialLocation: '/splash',
    redirect: (context, state) {
      final isAuthLoading = authState.isLoading || userProfile.isLoading;
      final isAuthenticated = authState.value != null;
      final profile = userProfile.value;
      final currentPath = state.uri.path;

      // Allow splash to run its initial checks
      if (currentPath == '/splash') return null;

      // Unauthenticated users
      if (!isAuthenticated) {
        if (currentPath == '/login' || currentPath == '/forgot-password') {
          return null;
        }
        return '/login';
      }

      // If user is authenticated but profile is still loading, stay on current page
      if (isAuthLoading) return null;

      // Authenticated but no profile in Firestore
      if (profile == null) {
        if (currentPath == '/account-problem') return null;
        return '/account-problem';
      }

      // Inactive account
      if (!profile.isActive) {
        if (currentPath == '/account-problem') return null;
        return '/account-problem';
      }

      // Role guards: prevent crossing into unauthorized dashboards
      final role = profile.role.toLowerCase();

      // If user tries to open login while authenticated
      if (currentPath == '/login' || currentPath == '/forgot-password') {
        if (role == 'ketua') return '/dashboard-ketua';
        if (role == 'pengurus') return '/dashboard-pengurus';
        return '/dashboard-anggota';
      }

      // Ketua-only routes
      if (currentPath.startsWith('/manage-accounts') && role != 'ketua') {
        return role == 'pengurus' ? '/dashboard-pengurus' : '/dashboard-anggota';
      }

      // Restrict unauthorized dashboard access
      if (currentPath == '/dashboard-ketua' && role != 'ketua') {
        return role == 'pengurus' ? '/dashboard-pengurus' : '/dashboard-anggota';
      }
      if (currentPath == '/dashboard-pengurus' && role != 'pengurus' && role != 'ketua') {
        return '/dashboard-anggota';
      }

      // Ketua & Pengurus only routes (activities create/edit, tasks create/edit)
      if ((currentPath == '/activities/create' ||
              currentPath == '/tasks/create' ||
              currentPath.startsWith('/activities/') && currentPath.endsWith('/edit') ||
              currentPath.startsWith('/tasks/') && currentPath.endsWith('/edit')) &&
          (role != 'ketua' && role != 'pengurus')) {
        return role == 'anggota' ? '/dashboard-anggota' : '/login';
      }

      return null;
    },
    routes: [
      GoRoute(
        path: '/splash',
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        path: '/login',
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: '/forgot-password',
        builder: (context, state) => const ForgotPasswordScreen(),
      ),
      GoRoute(
        path: '/account-problem',
        builder: (context, state) {
          final reason = state.extra as String?;
          return AccountProblemScreen(reason: reason);
        },
      ),

      // Dashboards
      GoRoute(
        path: '/dashboard-ketua',
        builder: (context, state) => const KetuaDashboardScreen(),
      ),
      GoRoute(
        path: '/dashboard-pengurus',
        builder: (context, state) => const PengurusDashboardScreen(),
      ),
      GoRoute(
        path: '/dashboard-anggota',
        builder: (context, state) => const AnggotaDashboardScreen(),
      ),

      // Activities
      GoRoute(
        path: '/activities',
        builder: (context, state) => const ActivityListScreen(),
      ),
      GoRoute(
        path: '/activities/create',
        builder: (context, state) => const ActivityFormScreen(),
      ),
      GoRoute(
        path: '/activities/:id',
        builder: (context, state) {
          final id = state.pathParameters['id']!;
          return ActivityDetailScreen(activityId: id);
        },
      ),
      GoRoute(
        path: '/activities/:id/edit',
        builder: (context, state) {
          final existing = state.extra as ActivityModel?;
          return ActivityFormScreen(existingActivity: existing);
        },
      ),

      // Tasks
      GoRoute(
        path: '/tasks',
        builder: (context, state) => const TaskListScreen(),
      ),
      GoRoute(
        path: '/tasks/create',
        builder: (context, state) => const TaskFormScreen(),
      ),
      GoRoute(
        path: '/tasks/:id',
        builder: (context, state) {
          final id = state.pathParameters['id']!;
          return TaskDetailScreen(taskId: id);
        },
      ),
      GoRoute(
        path: '/tasks/:id/edit',
        builder: (context, state) {
          final existing = state.extra as TaskModel?;
          return TaskFormScreen(existingTask: existing);
        },
      ),

      // Members
      GoRoute(
        path: '/members',
        builder: (context, state) => const MemberListScreen(),
      ),
      GoRoute(
        path: '/members/:uid',
        builder: (context, state) {
          final uid = state.pathParameters['uid']!;
          return MemberDetailScreen(uid: uid);
        },
      ),

      // Account Management (Ketua only)
      GoRoute(
        path: '/manage-accounts',
        builder: (context, state) => const ManageAccountsScreen(),
      ),
      GoRoute(
        path: '/manage-accounts/create',
        builder: (context, state) => const CreateAccountScreen(),
      ),

      // Attendance
      GoRoute(
        path: '/attendance-events',
        builder: (context, state) => const AttendanceEventsScreen(),
      ),
      GoRoute(
        path: '/attendance/create-event',
        builder: (context, state) {
          final initial = state.extra as ActivityModel?;
          return CreateAttendanceEventScreen(initialActivity: initial);
        },
      ),
      GoRoute(
        path: '/attendance/qr/:id',
        builder: (context, state) {
          final id = state.pathParameters['id']!;
          final event = state.extra as AttendanceEventModel?;
          return DisplayQrScreen(eventId: id, event: event);
        },
      ),
      GoRoute(
        path: '/attendance/scan',
        builder: (context, state) => const ScanQrScreen(),
      ),
      GoRoute(
        path: '/attendance/records/:id',
        builder: (context, state) {
          final id = state.pathParameters['id']!;
          return AttendanceEventRecordsScreen(eventId: id);
        },
      ),
      GoRoute(
        path: '/attendance-history',
        builder: (context, state) => const AttendanceHistoryScreen(),
      ),

      // Profile
      GoRoute(
        path: '/profile',
        builder: (context, state) => const ProfileScreen(),
      ),
      GoRoute(
        path: '/profile/change-password',
        builder: (context, state) => const ChangePasswordScreen(),
      ),
    ],
  );
});
