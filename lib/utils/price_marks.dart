/// Daily price marks for shareholdings, from the freshly fetched prices.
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
import 'package:foliopod/models/account_event.dart';
import 'package:foliopod/services/price_service.dart';

/// [accounts] with a price-update entry appended to every shareholding whose
/// freshly fetched price differs from the last one recorded, so the history
/// carries the price series, and the number of accounts so updated.
///
/// Prices that have not moved add nothing, and at most one mark is recorded
/// per calendar day, which keeps the history to a readable daily series
/// rather than an entry every time the app refreshes. 20260730 gjw
///
/// 20261223 gjw Moved out of AppProvider to keep it to a readable length.

(List<Account>, int) recordPriceMarks(List<Account> accounts, DateTime when) {
  final result = <Account>[];
  var updated = 0;
  for (final a in accounts) {
    if (!_shouldRecordPrice(a, when)) {
      result.add(a);
      continue;
    }
    result.add(
      a.applyEvent(
        AccountEvent(
          date: when,
          type: AccountEventType.priceUpdate,
          price: PriceService.price(a.symbol),
        ),
      ),
    );
    updated++;
  }

  return (result, updated);
}

/// Whether to add a price mark for [account] on [when]: only for a
/// shareholding with a freshly fetched price, only when that price has
/// moved, and only once per calendar day. The price on display is always
/// the latest fetched one, so skipping the rest of the day's movements thins
/// the history without staling the figures. 20260730 gjw

bool _shouldRecordPrice(Account account, DateTime when) {
  if (!account.isShares || account.symbol == null) return false;
  final fetched = PriceService.price(account.symbol);
  if (fetched == null) return false;
  if (account.hasPriceOn(when)) return false;
  final recorded = account.currentPrice;
  return recorded == null || (fetched - recorded).abs() >= 0.0001;
}
