import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:organa/core/constants/app_constants.dart';
import 'package:organa/shared/models/user_model.dart';

class MemberRepository {
  final FirebaseFirestore _firestore;

  MemberRepository({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  CollectionReference get _col => _firestore.collection(AppConstants.colUsers);

  Stream<List<UserModel>> streamAllMembers() {
    return _col
        .orderBy('name')
        .snapshots()
        .map((snapshot) =>
            snapshot.docs.map((doc) => UserModel.fromFirestore(doc)).toList());
  }

  Stream<List<UserModel>> streamActiveMembers() {
    return _col
        .where('isActive', isEqualTo: true)
        .snapshots()
        .map((snapshot) =>
            snapshot.docs.map((doc) => UserModel.fromFirestore(doc)).toList());
  }

  Future<void> toggleUserStatus(String uid, bool isActive) async {
    await _col.doc(uid).update({
      'isActive': isActive,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> updateUserPositionAndRole({
    required String uid,
    required String position,
    required String role,
  }) async {
    await _col.doc(uid).update({
      'position': position.trim(),
      'role': role,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }
}
