import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:organa/core/constants/app_constants.dart';
import 'package:organa/shared/models/activity_model.dart';

class ActivityRepository {
  final FirebaseFirestore _firestore;

  ActivityRepository({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  CollectionReference get _col => _firestore.collection(AppConstants.colActivities);

  Stream<List<ActivityModel>> streamActivities() {
    return _col
        .orderBy('startDate', descending: false)
        .snapshots()
        .map((snapshot) =>
            snapshot.docs.map((doc) => ActivityModel.fromFirestore(doc)).toList());
  }

  Future<ActivityModel?> getActivity(String id) async {
    final doc = await _col.doc(id).get();
    if (!doc.exists) return null;
    return ActivityModel.fromFirestore(doc);
  }

  Future<void> createActivity(ActivityModel activity) async {
    await _col.add(activity.toMap());
  }

  Future<void> updateActivity(ActivityModel activity) async {
    await _col.doc(activity.id).update(activity.toMap());
  }

  Future<void> updateProgress(String id, int progress, String status) async {
    await _col.doc(id).update({
      'progress': progress,
      'status': status,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> deleteActivity(String id) async {
    await _col.doc(id).delete();
  }
}
