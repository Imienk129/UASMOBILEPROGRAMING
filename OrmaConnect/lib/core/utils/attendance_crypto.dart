import 'dart:convert';
import 'package:crypto/crypto.dart';

class AttendanceCrypto {
  /// Generate a verifiable event token string
  static String generateEventToken({
    required String eventId,
    required String activityId,
    required int timestamp,
    required String secretSalt,
  }) {
    final raw = '$eventId:$activityId:$timestamp:$secretSalt';
    final bytes = utf8.encode(raw);
    final digest = sha256.convert(bytes);
    return digest.toString();
  }

  /// Create a QR payload json string
  static String createQrPayload({
    required String eventId,
    required String activityId,
    required String tokenHash,
  }) {
    return jsonEncode({
      'app': 'OrmaConnect',
      'eventId': eventId,
      'activityId': activityId,
      'tokenHash': tokenHash,
      't': DateTime.now().millisecondsSinceEpoch,
    });
  }

  /// Parse QR string safely
  static Map<String, dynamic>? parseQrPayload(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic> &&
          decoded['app'] == 'OrmaConnect' &&
          decoded['eventId'] != null &&
          decoded['tokenHash'] != null) {
        return decoded;
      }
      return null;
    } catch (_) {
      return null;
    }
  }
}
