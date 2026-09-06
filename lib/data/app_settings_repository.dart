import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';

class AppSettingsRepository {
  static const String _boxName = 'settings_box';
  static const String _settingsField = 'settings';

  String _keyForUid(String uid, String key) => '${key}_$uid';

  Future<Box> _openBox() => Hive.openBox(_boxName);

  DocumentReference<Map<String, dynamic>> _userDoc(String uid) {
    return FirebaseFirestore.instance.collection('users').doc(uid);
  }

  Future<void> _mergeRemoteToLocal(
    String uid, {
    required Map<String, dynamic>? remote,
  }) async {
    if (remote == null) return;
    final box = await _openBox();

    if (remote.containsKey('themeMode')) {
      final v = remote['themeMode'];
      if (v is String && v.trim().isNotEmpty) {
        await box.put(_keyForUid(uid, 'theme_mode'), v.trim());
      }
    }

    if (remote.containsKey('popupNotificationsEnabled')) {
      final v = remote['popupNotificationsEnabled'];
      if (v is bool) {
        await box.put(
          _keyForUid(uid, 'popup_notifications_enabled'),
          v,
        );
      }
    }

    if (remote.containsKey('healthSyncEnabled')) {
      final v = remote['healthSyncEnabled'];
      if (v is bool) {
        await box.put(
          _keyForUid(uid, 'health_sync_enabled'),
          v,
        );
      }
    }
  }

  Future<void> pullFromCloud() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    try {
      final snap = await _userDoc(uid).get();
      final data = snap.data();
      final settings = (data?[_settingsField] is Map)
          ? Map<String, dynamic>.from(data![_settingsField] as Map)
          : null;
      await _mergeRemoteToLocal(uid, remote: settings);
    } catch (_) {
      // ignore
    }
  }

  Future<void> pushToCloud() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    final box = await _openBox();

    final themeMode = (box.get(_keyForUid(uid, 'theme_mode')) as String?)?.trim();
    final popup = box.get(_keyForUid(uid, 'popup_notifications_enabled')) as bool?;
    final health = box.get(_keyForUid(uid, 'health_sync_enabled')) as bool?;

    final payload = <String, dynamic>{
      if (themeMode != null && themeMode.isNotEmpty) 'themeMode': themeMode,
      if (popup != null) 'popupNotificationsEnabled': popup,
      if (health != null) 'healthSyncEnabled': health,
      'updatedAt': FieldValue.serverTimestamp(),
    };

    try {
      await _userDoc(uid).set({
        _settingsField: payload,
      }, SetOptions(merge: true));
    } catch (_) {
      // ignore
    }
  }

  Future<ThemeMode> getThemeMode() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    final box = await _openBox();

    final raw = uid == null
        ? (box.get('theme_mode') as String?)
        : (box.get(_keyForUid(uid, 'theme_mode')) as String?);

    if (raw == 'dark') return ThemeMode.dark;
    return ThemeMode.light;
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    final box = await _openBox();

    final value = mode == ThemeMode.dark ? 'dark' : 'light';
    if (uid == null) {
      await box.put('theme_mode', value);
    } else {
      await box.put(_keyForUid(uid, 'theme_mode'), value);
    }

    await pushToCloud();
  }

  Future<bool> getPopupNotificationsEnabled() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return true;

    final box = await _openBox();
    return (box.get(
          _keyForUid(uid, 'popup_notifications_enabled'),
          defaultValue: true,
        ) as bool?) ??
        true;
  }

  Future<void> setPopupNotificationsEnabled(bool enabled) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    final box = await _openBox();
    await box.put(_keyForUid(uid, 'popup_notifications_enabled'), enabled);
    await pushToCloud();
  }

  Future<bool> getHealthSyncEnabled() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return true;

    final box = await _openBox();
    return (box.get(
          _keyForUid(uid, 'health_sync_enabled'),
          defaultValue: true,
        ) as bool?) ??
        true;
  }

  Future<void> setHealthSyncEnabled(bool enabled) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    final box = await _openBox();
    await box.put(_keyForUid(uid, 'health_sync_enabled'), enabled);
    await pushToCloud();
  }
}
