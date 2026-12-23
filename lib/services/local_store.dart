/// LocalStore — the accounts held on this device until a Pod is in use.
///
// Time-stamp: <Wednesday 2026-12-23 12:00:00 +1100 Graham Williams>
///
/// Copyright (C) 2026, Togaware Pty Ltd
///
/// Licensed under the GNU General Public License, Version 3 (the "License");
///
/// License: https://opensource.org/license/gpl-3-0

library;

import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'package:shared_preferences/shared_preferences.dart';

import 'package:foliopod/models/account.dart';

/// The accounts, with their histories, kept in SharedPreferences on this
/// device.
///
/// 20261223 gjw FolioPod opens straight into the app with no login, and the
/// accounts made then live here. At the first Pod login they are merged into
/// the Pod and this copy is cleared, after which the Pod is the home for the
/// accounts. The share price and exchange rate caches are device data either
/// way and are not kept here.
///
/// PRIVACY. The Pod copy is encrypted; this one is plain JSON in the app's
/// private storage, readable by anything with access to the unlocked device.
/// It never leaves the device.

class LocalStore {
  LocalStore._();

  static const _accountsKey = 'local_accounts';

  /// Write the accounts. Failures are logged, never thrown.

  static Future<void> save(List<Account> accounts) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _accountsKey,
        jsonEncode(accounts.map((a) => a.toJson()).toList()),
      );
    } catch (e) {
      debugPrint('[LocalStore] save error: $e');
    }
  }

  /// Read the accounts, empty when there are none.

  static Future<List<Account>> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();

      return _decode(prefs.getString(_accountsKey));
    } catch (e) {
      debugPrint('[LocalStore] load error: $e');

      return [];
    }
  }

  /// Forget the device copy, once it has been merged into the Pod.

  static Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_accountsKey);
  }

  /// Decode a stored JSON array, treating anything unparseable as empty
  /// rather than refusing to start.

  static List<Account> _decode(String? json) {
    if (json == null || json.isEmpty) return [];
    try {
      return (jsonDecode(json) as List)
          .map((j) => Account.fromJson(j as Map<String, dynamic>))
          .toList();
    } catch (e) {
      debugPrint('[LocalStore] discarding unreadable data: $e');

      return [];
    }
  }
}
