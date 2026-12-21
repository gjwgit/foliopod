/// The "What to record" guidance for the RecordEvent dialog's dropdown.
///
// Time-stamp: <2026-12-21>
///
/// Copyright (C) 2026, Togaware Pty Ltd
///
/// Licensed under the GNU General Public License, Version 3

library;

import 'package:foliopod/models/account.dart';

const _superTypeHelp = '''

**What to record**

- **Contribution** — money paid into the fund by you or your
  employer; added to the balance.
- **Earnings** — the investment return credited by the fund. Enter a
  negative amount for a loss. Counts as income earned.
- **Fee** — an administration, investment or insurance charge
  deducted from the balance.
- **Balance Update** — set the balance to match your fund statement;
  the old balance is kept in the history.

''';

/// The Rate Change guidance: for an offset the rate is the home
/// loan's, recorded for information only. 20261221 gjw
String _rateChangeHelp(Account account) => account.isOffset
    ? '''- **Rate Change** — the home loan's interest rate changed; it
  estimates the offset's benefit and is not added into any total.'''
    : '''- **Rate Change** — the bank changed the interest rate; the old rate is
  kept in the history.''';

String _cashTypeHelp(Account account) =>
    '''

**What to record**

- **Interest** — interest credited by the bank; added to the balance.
- **Deposit** — money deposited into the account; added to the
  balance.
- **Fee** — an account or transaction charge; deducted from the
  balance.
${_rateChangeHelp(account)}
- **Balance Update** — set the balance to match the bank; the old
  balance is kept in the history.

''';

const _sharesTypeHelp = '''

**What to record**

- **Buy** — units acquired; added to the holding, with the price paid
  recorded for the history.
- **Sell** — units disposed of; subtracted from the holding.
- **Dividend** — cash dividend received; counts as income earned and
  leaves the units unchanged.
- **Price Update** — a newly observed share price; the old price is
  kept in the history. One is recorded automatically each day the
  fetched price has moved.
- **Balance Update** — set the units held to match your broker; the
  old figure is kept in the history.

''';

/// The guidance for the Record dropdown, matching the kind of account.
String recordTypeHelp(Account account) {
  if (account.isShares) return _sharesTypeHelp;
  return account.isSuper ? _superTypeHelp : _cashTypeHelp(account);
}
