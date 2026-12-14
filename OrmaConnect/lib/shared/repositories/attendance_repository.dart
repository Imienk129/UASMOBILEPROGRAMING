import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:organa/core/constants/app_constants.dart';
import 'package:organa/shared/models/attendance_model.dart';

class AttendanceRepository {
  final FirebaseFirestore _firestore;

  AttendanceRepository({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  CollectionReference get _eventsCol =>
      _firestore.collection(AppConstants.colAttendanceEvents);
  CollectionReference get _recordsCol =>
      _firestore.collection(AppConstants.colAttendanceRecords);

  Stream<List<AttendanceEventModel>> streamActiveEvents() {
    return _eventsCol
        .where('isActive', isEqualTo: true)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => AttendanceEventModel.fromFirestore(doc))
            .toList());
  }

  Stream<List<AttendanceEventModel>> streamAllEvents() {
    return _eventsCol
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => AttendanceEventModel.fromFirestore(doc))
            .toList());
  }

  Future<AttendanceEventModel?> getEvent(String eventId) async {
    final doc = await _eventsCol.doc(eventId).get();
    if (!doc.exists) return null;
    return AttendanceEventModel.fromFirestore(doc);
  }

  Future<String> createEvent(AttendanceEventModel event) async {
    final docRef = await _eventsCol.add(event.toMap());
    return docRef.id;
  }

  Future<void> closeEvent(String eventId) async {
    await _eventsCol.doc(eventId).update({'isActive': false});
  }

  Stream<List<AttendanceRecordModel>> streamRecordsForEvent(String eventId) {
    return _recordsCol
        .where('eventId', isEqualTo: eventId)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => AttendanceRecordModel.fromFirestore(doc))
            .toList());
  }

  Stream<List<AttendanceRecordModel>> streamRecordsForUser(String userId) {
    return _recordsCol
        .where('userId', isEqualTo: userId)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => AttendanceRecordModel.fromFirestore(doc))
            .toList());
  }

  Future<bool> hasUserAttended(String eventId, String userId) async {
    final query = await _recordsCol
        .where('eventId', isEqualTo: eventId)
        .where('userId', isEqualTo: userId)
        .limit(1)
        .get();
    return query.docs.isNotEmpty;
  }

  Future<void> recordAttendance(AttendanceRecordModel record) async {
    // Unique record document ID: ${eventId}_${userId} prevents duplicate records
    final recordId = '${record.eventId}_${record.userId}';
    await _recordsCol.doc(recordId).set(record.toMap());
  }
}
