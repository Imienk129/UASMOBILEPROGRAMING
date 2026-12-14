import 'package:cloud_firestore/cloud_firestore.dart';

class AttendanceEventModel {
  final String id;
  final String activityId;
  final String title;
  final String tokenHash;
  final DateTime startTime;
  final DateTime endTime;
  final bool isActive;
  final String createdBy;
  final DateTime createdAt;

  AttendanceEventModel({
    required this.id,
    required this.activityId,
    required this.title,
    required this.tokenHash,
    required this.startTime,
    required this.endTime,
    required this.isActive,
    required this.createdBy,
    required this.createdAt,
  });

  bool get isWithinTimeWindow {
    final now = DateTime.now();
    return now.isAfter(startTime) && now.isBefore(endTime) && isActive;
  }

  factory AttendanceEventModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return AttendanceEventModel(
      id: doc.id,
      activityId: data['activityId'] ?? '',
      title: data['title'] ?? '',
      tokenHash: data['tokenHash'] ?? '',
      startTime: (data['startTime'] as Timestamp?)?.toDate() ?? DateTime.now(),
      endTime: (data['endTime'] as Timestamp?)?.toDate() ??
          DateTime.now().add(const Duration(hours: 2)),
      isActive: data['isActive'] ?? true,
      createdBy: data['createdBy'] ?? '',
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'activityId': activityId,
      'title': title,
      'tokenHash': tokenHash,
      'startTime': Timestamp.fromDate(startTime),
      'endTime': Timestamp.fromDate(endTime),
      'isActive': isActive,
      'createdBy': createdBy,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }
}

class AttendanceRecordModel {
  final String id;
  final String eventId;
  final String userId;
  final String userName;
  final DateTime attendanceTime;
  final String status; // 'present', 'late'

  AttendanceRecordModel({
    required this.id,
    required this.eventId,
    required this.userId,
    required this.userName,
    required this.attendanceTime,
    required this.status,
  });

  factory AttendanceRecordModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return AttendanceRecordModel(
      id: doc.id,
      eventId: data['eventId'] ?? '',
      userId: data['userId'] ?? '',
      userName: data['userName'] ?? '',
      attendanceTime:
          (data['attendanceTime'] as Timestamp?)?.toDate() ?? DateTime.now(),
      status: data['status'] ?? 'present',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'eventId': eventId,
      'userId': userId,
      'userName': userName,
      'attendanceTime': Timestamp.fromDate(attendanceTime),
      'status': status,
    };
  }
}
