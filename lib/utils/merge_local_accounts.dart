/// Merge the accounts kept on this device into those loaded from the Pod.
///
// Time-stamp: <Wednesday 2026-12-23 12:00:00 +1100 Graham Williams>
///
/// Copyright (C) 2026, Togaware Pty Ltd
///
/// Licensed under the GNU General Public License, Version 3 (the "License");
///
/// License: https://opensource.org/license/gpl-3-0

library;

import 'package:foliopod/models/account.dart';

/// The [pod] accounts followed by any [local] account the Pod does not
/// already have, and the number of [local] accounts so added.
///
/// 20261223 gjw Two copies of the same account are told apart by id, as an
/// import of a backup is, and the Pod copy wins: an account that reached the
/// Pod (from a backup, say) is never overwritten by an older device copy.
/// Accounts made on the device have fresh ids, so they are all added, even
/// one that shares a name with a Pod account.

(List<Account>, int) mergeLocalAccounts(
  List<Account> pod,
  List<Account> local,
) {
  final ids = {for (final a in pod) a.id};
  final fresh = local.where((a) => ids.add(a.id)).toList();

  return ([...pod, ...fresh], fresh.length);
}
