import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:eClassify/utils/hive_keys.dart';
import 'package:hive/hive.dart';

class PasswordResetCooldown {
  PasswordResetCooldown._();

  // Existing email reset cooldown remains unchanged.
  static const duration = Duration(minutes: 5);

  // Phone OTP requested behavior.
  static const phoneBaseDuration = Duration(seconds: 60);
  static const phoneMaxDuration = Duration(minutes: 5);

  static const _keyPrefix = 'passwordResetCooldown_';
  static const _attemptKeyPrefix = 'passwordResetCooldownAttempt_';

  static String emailIdentifier(String email) =>
      'email:${email.trim().toLowerCase()}';

  static String phoneIdentifier(String phoneCode, String phoneNumber) =>
      'phone:${phoneCode.replaceAll('+', '').trim()}:${phoneNumber.trim()}';

  static Duration remainingFor(String identifier, {DateTime? now}) {
    final box = Hive.box(HiveKeys.authBox);

    final storedAt = box.get(_storageKey(identifier)) as int?;
    if (storedAt == null) {
      return Duration.zero;
    }

    final elapsed = (now ?? DateTime.now()).difference(
      DateTime.fromMillisecondsSinceEpoch(storedAt),
    );

    final cooldown = _durationFor(identifier);
    final remaining = cooldown - elapsed;

    return remaining.isNegative ? Duration.zero : remaining;
  }

  static Duration nextDurationFor(String identifier) {
    if (!identifier.startsWith('phone:')) {
      return duration;
    }

    final box = Hive.box(HiveKeys.authBox);
    final currentAttempt = box.get(_attemptKey(identifier)) as int? ?? 0;
    final nextAttempt = (currentAttempt + 1).clamp(1, 5);

    return Duration(
      seconds: (phoneBaseDuration.inSeconds * nextAttempt).clamp(
        phoneBaseDuration.inSeconds,
        phoneMaxDuration.inSeconds,
      ),
    );
  }

  static Future<void> start(String identifier, {DateTime? now}) async {
    final box = Hive.box(HiveKeys.authBox);

    if (identifier.startsWith('phone:')) {
      final currentAttempt = box.get(_attemptKey(identifier)) as int? ?? 0;

      await box.put(_attemptKey(identifier), (currentAttempt + 1).clamp(1, 5));
    }

    await box.put(
      _storageKey(identifier),
      (now ?? DateTime.now()).millisecondsSinceEpoch,
    );
  }

  static Future<void> reset(String identifier) async {
    final box = Hive.box(HiveKeys.authBox);

    await box.delete(_storageKey(identifier));
    await box.delete(_attemptKey(identifier));
  }

  static Duration _durationFor(String identifier) {
    if (!identifier.startsWith('phone:')) {
      return duration;
    }

    final box = Hive.box(HiveKeys.authBox);
    final attempt = (box.get(_attemptKey(identifier)) as int? ?? 1).clamp(1, 5);

    return Duration(
      seconds: (phoneBaseDuration.inSeconds * attempt).clamp(
        phoneBaseDuration.inSeconds,
        phoneMaxDuration.inSeconds,
      ),
    );
  }

  static String format(Duration duration) {
    final totalSeconds = duration.inSeconds.clamp(0, 300);
    final minutes = totalSeconds ~/ 60;
    final seconds = totalSeconds % 60;

    return '$minutes:${seconds.toString().padLeft(2, '0')}';
  }

  static String _storageKey(String identifier) =>
      '$_keyPrefix${sha256.convert(utf8.encode(identifier))}';

  static String _attemptKey(String identifier) =>
      '$_attemptKeyPrefix${sha256.convert(utf8.encode(identifier))}';
}
