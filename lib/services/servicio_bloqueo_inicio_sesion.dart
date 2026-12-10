import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Local countdown persistence is presentation-only. The Supabase Auth hook is
/// the authority and continues to reject attempts after app data is cleared.
class LoginLockDisplayService {
  static const _countPrefix = 'auth_fail_count_';
  static const _untilPrefix = 'auth_lock_until_';

  String _key(String prefix, String email) =>
      '$prefix${sha256.convert(utf8.encode(email.trim().toLowerCase()))}';

  Future<DateTime?> readLock(String email) async {
    final prefs = await SharedPreferences.getInstance();
    final key = _key(_untilPrefix, email);
    final milliseconds = prefs.getInt(key);
    if (milliseconds == null) return null;
    final until = DateTime.fromMillisecondsSinceEpoch(milliseconds);
    if (!until.isAfter(DateTime.now())) {
      await clear(email);
      return null;
    }
    return until;
  }

  Future<DateTime?> recordFailedAttempt(
    String email, {
    DateTime? serverLockUntil,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final countKey = _key(_countPrefix, email);
    final untilKey = _key(_untilPrefix, email);

    if (serverLockUntil != null) {
      await prefs.setInt(untilKey, serverLockUntil.millisecondsSinceEpoch);
      await prefs.setInt(countKey, 3);
      return serverLockUntil;
    }

    final count = (prefs.getInt(countKey) ?? 0) + 1;
    await prefs.setInt(countKey, count > 3 ? 3 : count);
    if (count >= 3) {
      final until = DateTime.now().add(const Duration(minutes: 5));
      await prefs.setInt(untilKey, until.millisecondsSinceEpoch);
      return until;
    }
    return null;
  }

  Future<void> clear(String email) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key(_countPrefix, email));
    await prefs.remove(_key(_untilPrefix, email));
  }
}
