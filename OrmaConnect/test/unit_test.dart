import 'package:flutter_test/flutter_test.dart';
import 'package:organa/core/constants/app_constants.dart';
import 'package:organa/core/utils/attendance_crypto.dart';
import 'package:organa/shared/models/user_model.dart';

void main() {
  group('OrmaConnect Core Models & Crypto Tests', () {
    test('UserModel role getters work accurately', () {
      final ketua = UserModel(
        uid: 'user_1',
        name: 'Ketua Umum',
        email: 'ketua@kampus.ac.id',
        phone: '08123456789',
        role: AppConstants.roleKetua,
        position: 'Ketua',
        isActive: true,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );

      expect(ketua.isKetua, isTrue);
      expect(ketua.isPengurus, isFalse);
      expect(ketua.isAnggota, isFalse);

      final pengurus = ketua.copyWith(role: AppConstants.rolePengurus);
      expect(pengurus.isPengurus, isTrue);
      expect(pengurus.isKetua, isFalse);

      final anggota = ketua.copyWith(role: AppConstants.roleAnggota);
      expect(anggota.isAnggota, isTrue);
    });

    test('AttendanceCrypto generates and validates QR payload correctly', () {
      const eventId = 'event_abc_123';
      const activityId = 'activity_456';
      final timestamp = DateTime.now().millisecondsSinceEpoch;

      final token = AttendanceCrypto.generateEventToken(
        eventId: eventId,
        activityId: activityId,
        timestamp: timestamp,
        secretSalt: 'test_salt_secret',
      );

      expect(token, isNotEmpty);
      expect(token.length, equals(64)); // SHA-256 hex string length

      final qrPayload = AttendanceCrypto.createQrPayload(
        eventId: eventId,
        activityId: activityId,
        tokenHash: token,
      );

      final parsed = AttendanceCrypto.parseQrPayload(qrPayload);
      expect(parsed, isNotNull);
      expect(parsed!['app'], equals('OrmaConnect'));
      expect(parsed['eventId'], equals(eventId));
      expect(parsed['tokenHash'], equals(token));
    });

    test('AttendanceCrypto rejects corrupted QR payloads', () {
      expect(AttendanceCrypto.parseQrPayload('invalid-string'), isNull);
      expect(AttendanceCrypto.parseQrPayload('{"app":"OtherApp"}'), isNull);
    });
  });
}
