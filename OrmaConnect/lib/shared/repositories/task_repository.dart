import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:organa/core/constants/app_constants.dart';
import 'package:organa/shared/models/task_model.dart';

class TaskRepository {
  final FirebaseFirestore _firestore;

  TaskRepository({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  CollectionReference get _col => _firestore.collection(AppConstants.colTasks);

  Stream<List<TaskModel>> streamAllTasks() {
    return _col
        .orderBy('deadline', descending: false)
        .snapshots()
        .map((snapshot) =>
            snapshot.docs.map((doc) => TaskModel.fromFirestore(doc)).toList());
  }

  Stream<List<TaskModel>> streamTasksForUser(String uid) {
    return _col
        .where('assignedTo', isEqualTo: uid)
        .snapshots()
        .map((snapshot) {
      final list = snapshot.docs.map((doc) => TaskModel.fromFirestore(doc)).toList();
      list.sort((a, b) => a.deadline.compareTo(b.deadline));
      return list;
    });
  }

  Stream<List<TaskModel>> streamTasksForActivity(String activityId) {
    return _col
        .where('activityId', isEqualTo: activityId)
        .snapshots()
        .map((snapshot) =>
            snapshot.docs.map((doc) => TaskModel.fromFirestore(doc)).toList());
  }

  Future<void> createTask(TaskModel task) async {
    await _col.add(task.toMap());
  }

  Future<void> updateTask(TaskModel task) async {
    await _col.doc(task.id).update(task.toMap());
  }

  Future<void> updateTaskStatus(String id, String status) async {
    await _col.doc(id).update({
      'status': status,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> deleteTask(String id) async {
    await _col.doc(id).delete();
  }
}
