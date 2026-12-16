import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'database.dart';

class AppState extends ChangeNotifier {
  AppState() {
    _initialize();
  }

  bool loading = true;
  Map<String, dynamic>? currentUser;
  Map<String, Object?> settings = {};
  Map<String, Object?> dashboard = {};

  Future<void> _initialize() async {
    try {
      await refresh();
      final prefs = await SharedPreferences.getInstance();
      final session = prefs.getInt('session_user_id');
      if (session != null) {
        final users = await AppDatabase.instance.query('users');
        final matches = users.where((user) => user['id'] == session).toList();
        if (matches.isNotEmpty) {
          currentUser = Map<String, dynamic>.from(matches.first);
        }
      }
    } catch (_) {
      settings = {};
      dashboard = {};
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  Future<void> refresh() async {
    final settingsRows = await AppDatabase.instance.query('hotel_settings');
    settings = settingsRows.isEmpty ? {} : settingsRows.first;
    dashboard = await AppDatabase.instance.dashboard();
    notifyListeners();
  }

  String hashPassword(String password) =>
      sha256.convert(utf8.encode(password)).toString();

  Future<String?> register({
    required String fullName,
    required String email,
    required String phone,
    required String username,
    required String password,
  }) async {
    if (fullName.trim().isEmpty ||
        email.trim().isEmpty ||
        username.trim().isEmpty ||
        password.length < 6) {
      return 'Complete all fields and use at least 6 password characters.';
    }
    final db = await AppDatabase.instance.database;
    final duplicate = await db.query(
      'users',
      where: 'email = ? OR username = ?',
      whereArgs: [email.trim().toLowerCase(), username.trim()],
      limit: 1,
    );
    if (duplicate.isNotEmpty) return 'Email or username already exists.';
    await AppDatabase.instance.insert('users', {
      'full_name': fullName.trim(),
      'email': email.trim().toLowerCase(),
      'phone': phone.trim(),
      'username': username.trim(),
      'password_hash': hashPassword(password),
      'role': 'Receptionist',
      'created_at': DateTime.now().toIso8601String(),
    });
    await login(username, password, remember: true);
    return null;
  }

  Future<String?> createInitialAdmin({
    required String fullName,
    required String username,
    required String email,
    required String password,
  }) async {
    final users = await AppDatabase.instance.query('users');
    if (users.isNotEmpty) return 'An account already exists.';
    await AppDatabase.instance.insert('users', {
      'full_name': fullName,
      'email': email.toLowerCase(),
      'username': username,
      'password_hash': hashPassword(password),
      'role': 'Administrator',
      'created_at': DateTime.now().toIso8601String(),
    });
    await login(username, password, remember: true);
    return null;
  }

  Future<String?> login(
    String login,
    String password, {
    bool remember = false,
  }) async {
    final user = await AppDatabase.instance.userByLogin(login.trim());
    if (user.isEmpty || user['password_hash'] != hashPassword(password)) {
      return 'Invalid username/email or password.';
    }
    currentUser = Map<String, dynamic>.from(user);
    final prefs = await SharedPreferences.getInstance();
    if (remember) {
      await prefs.setInt('session_user_id', user['id'] as int);
    } else {
      await prefs.remove('session_user_id');
    }
    notifyListeners();
    return null;
  }

  Future<void> logout() async {
    currentUser = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('session_user_id');
    notifyListeners();
  }

  Future<String?> changePassword(String current, String next) async {
    if (next.length < 6) return 'Use at least 6 password characters.';
    final id = currentUser?['id'] as int?;
    if (id == null) return 'No active session.';
    final users = await AppDatabase.instance.query(
      'users',
      where: 'id = ?',
      whereArgs: [id],
    );
    if (users.isEmpty ||
        users.first['password_hash'] != hashPassword(current)) {
      return 'Current password is incorrect.';
    }
    await AppDatabase.instance.update('users', {
      'password_hash': hashPassword(next),
    }, id);
    return null;
  }

  Future<String?> resetPassword(String login, String newPassword) async {
    if (newPassword.length < 6) {
      return 'Use at least 6 password characters.';
    }
    final user = await AppDatabase.instance.userByLogin(login.trim());
    if (user.isEmpty) return 'No account matches that email or username.';
    await AppDatabase.instance.update('users', {
      'password_hash': hashPassword(newPassword),
    }, user['id'] as int);
    return null;
  }

  Future<void> saveSettings(Map<String, Object?> values) async {
    await AppDatabase.instance.update('hotel_settings', values, 1);
    await refresh();
  }
}
