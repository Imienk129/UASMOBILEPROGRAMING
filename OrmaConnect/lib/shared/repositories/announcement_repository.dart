import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:organa/core/constants/app_constants.dart';
import 'package:organa/shared/models/announcement_model.dart';

class AnnouncementRepository {
  final FirebaseFirestore _firestore;

  AnnouncementRepository({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  CollectionReference get _col =>
      _firestore.collection(AppConstants.colAnnouncements);

  Stream<List<AnnouncementModel>> streamAnnouncements() {
    return _col
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => AnnouncementModel.fromFirestore(doc))
            .toList());
  }

  Future<void> createAnnouncement(AnnouncementModel announcement) async {
    await _col.add(announcement.toMap());
  }

  Future<void> deleteAnnouncement(String id) async {
    await _col.doc(id).delete();
  }
}
