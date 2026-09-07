import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:hive_flutter/hive_flutter.dart';

class InAppNotificationsRepository {
  static const String _boxName = 'in_app_notifications_box';

  String _scopedBoxName() {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    return uid == null ? _boxName : '${_boxName}_$uid';
  }

  Future<Box> _openBox() => Hive.openBox(_scopedBoxName());

  String _keyFor({required int notificationId, required DateTime createdAt}) {
    return '${createdAt.microsecondsSinceEpoch}_$notificationId';
  }

  Map<String, dynamic> _normalize(Map<dynamic, dynamic> raw) {
    return raw.map((k, v) => MapEntry(k.toString(), v));
  }

  Future<void> add({
    required int notificationId,
    required String title,
    required String body,
    required String type,
    DateTime? scheduledFor,
  }) async {
    final box = await _openBox();
    final now = DateTime.now();
    final createdAt = scheduledFor ?? now;

    final key = _keyFor(notificationId: notificationId, createdAt: createdAt);
    await box.put(key, {
      'notificationId': notificationId,
      'type': type,
      'title': title,
      'body': body,
      'createdAt': createdAt.toIso8601String(),
      'scheduledFor': scheduledFor?.toIso8601String(),
      'isRead': false,
    });
  }

  Future<int> unreadCount() async {
    final box = await _openBox();
    int count = 0;
    for (final v in box.values) {
      if (v is Map) {
        final m = _normalize(v);
        if ((m['isRead'] as bool?) != true) {
          count++;
        }
      }
    }
    return count;
  }

  ValueListenable<Box>? listenableSync() {
    try {
      final box = Hive.box(_scopedBoxName());
      return box.listenable();
    } catch (_) {
      return null;
    }
  }

  Future<ValueListenable<Box>> listenable() async {
    final box = await _openBox();
    return box.listenable();
  }

  Future<List<Map<String, dynamic>>> getAllSorted() async {
    final box = await _openBox();
    final out = <Map<String, dynamic>>[];
    for (final entry in box.toMap().entries) {
      final v = entry.value;
      if (v is Map) {
        final m = _normalize(v);
        out.add({...m, 'key': entry.key.toString()});
      }
    }

    DateTime? createdAtOf(Map<String, dynamic> m) {
      final raw = (m['createdAt'] as String?)?.trim();
      if (raw == null || raw.isEmpty) return null;
      return DateTime.tryParse(raw);
    }

    out.sort((a, b) {
      final aDt = createdAtOf(a);
      final bDt = createdAtOf(b);
      if (aDt == null && bDt == null) return 0;
      if (aDt == null) return 1;
      if (bDt == null) return -1;
      return bDt.compareTo(aDt);
    });

    return out;
  }

  Future<void> markAllRead() async {
    final box = await _openBox();
    for (final key in box.keys) {
      final raw = box.get(key);
      if (raw is! Map) continue;
      final m = _normalize(raw);
      if ((m['isRead'] as bool?) == true) continue;
      m['isRead'] = true;
      await box.put(key, m);
    }
  }

  Future<void> toggleRead(String key) async {
    final box = await _openBox();
    final raw = box.get(key);
    if (raw is! Map) return;
    final m = _normalize(raw);
    final current = (m['isRead'] as bool?) ?? false;
    m['isRead'] = !current;
    await box.put(key, m);
  }

  Future<void> delete(String key) async {
    final box = await _openBox();
    await box.delete(key);
  }

  Future<void> clearAll() async {
    final box = await _openBox();
    await box.clear();
  }
}
