/// AccountTile — a single account row in the list.
///
// Time-stamp: <2026-07-27>
///
/// Copyright (C) 2026, Togaware Pty Ltd
///
/// Licensed under the GNU General Public License, Version 3

library;

import 'package:gap/gap.dart';
import 'package:intl/intl.dart';
import 'package:markdown_tooltip/markdown_tooltip.dart';
import 'package:material_ui/material_ui.dart';

import 'package:foliopod/constants/app.dart' show baseCurrency;
import 'package:foliopod/models/account.dart';
import 'package:foliopod/services/exchange_service.dart';
import 'package:foliopod/services/money_format.dart';
import 'package:foliopod/services/portfolio_service.dart';

class AccountTile extends StatelessWidget {
  final Account account;
  final VoidCallback onTap;
  final VoidCallback onRecord;
  final VoidCallback onDelete;

  const AccountTile({
    super.key,
    required this.account,
    required this.onTap,
    required this.onRecord,
    required this.onDelete,
  });

  /// Minimum tile width at which the change-since-1-July column shows.
  static const _wideTile = 560.0;

  /// A distinct icon per kind of account so the list reads at a glance:
  /// a piggy bank for savings, exchange arrows for an everyday
  /// transaction account, a clock for a term deposit, a house for an
  /// offset, a chart for a shareholding, and a beach umbrella for the
  /// superannuation that pays for it. A closed account shows a padlock
  /// whatever its kind. 20260730 gjw
  IconData get _leadingIcon {
    if (account.isClosed) return Icons.lock_outline;
    return switch (account.type) {
      AccountType.savings => Icons.savings_outlined,
      AccountType.transaction => Icons.swap_horiz,
      AccountType.termDeposit => Icons.schedule,
      AccountType.offset => Icons.home_outlined,
      AccountType.shares => Icons.show_chart,
      AccountType.superannuation => Icons.beach_access,
      AccountType.other => Icons.account_balance,
    };
  }

  /// The line under the holding: the market price for a shareholding,
  /// the interest rate for a rate-bearing account, and nothing at all
  /// for a superannuation fund with no crediting rate recorded, where
  /// `0.00% p.a.` would be noise. 20260731 gjw
  String? _secondLine(double? price) {
    if (account.isShares) {
      return price != null
          ? '@ ${formatCurrencyAmount(price, account.currency)}'
          : '@ —';
    }
    if (account.isSuper && account.currentRate == 0) return null;

    // 20261221 gjw An offset's rate is its home loan's, so say so.

    return account.isOffset ? 'Loan ${account.rateStr}' : account.rateStr;
  }

  /// The change in value since 1 July and, where a rate is recorded, the
  /// monthly interest that rate implies. Shown only on wide tiles.
  Widget _changeColumn(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final change = PortfolioService.changeSinceFYStart(account);
    final unknown = change == null;
    // A gain takes the app's primary green, a loss the error colour, so
    // both follow the active theme.
    final colour = unknown
        ? cs.onSurfaceVariant
        : (change >= 0 ? cs.primary : cs.error);
    final label = unknown
        ? '—'
        : '${change >= 0 ? '+' : '−'}'
              '${formatCurrencyAmount(change.abs(), account.currency)}';
    final monthly = PortfolioService.estimatedMonthly(account);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        _stat(
          context,
          label: 'Since 1 Jul',
          value: label,
          colour: colour,
          tooltip: _changeHelp(unknown),
        ),
        // Only where a rate has been supplied to base it on. 20260731 gjw
        if (monthly != null) ...[
          const Gap(2),
          _stat(
            context,
            label: _monthlyLabel,
            value: formatCurrencyAmount(monthly, account.currency),
            colour: cs.primary,
            tooltip: _monthlyHelp,
          ),
        ],
      ],
    );
  }

  /// A caption and its figure on one line, with their own tooltip.
  Widget _stat(
    BuildContext context, {
    required String label,
    required String value,
    required Color colour,
    required String tooltip,
  }) {
    final cs = Theme.of(context).colorScheme;
    return MarkdownTooltip(
      message: tooltip,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant),
          ),
          const Gap(6),
          Text(
            value,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: colour,
            ),
          ),
        ],
      ),
    );
  }

  /// An offset account's rate is loan interest it saves rather than
  /// income it earns, so its figure is a benefit. 20260731 gjw
  String get _monthlyLabel => account.isOffset ? 'Benefit' : 'Monthly';

  String get _monthlyHelp =>
      '''

**$_monthlyLabel**

What the current balance would ${account.isOffset ? 'save' : 'earn'} in
a month at ${account.isOffset ? 'the home loan rate of ' : ''}${account.rateStr},
as a twelfth of the annual rate. An
estimate only: it takes no account of compounding, of fees, of any
conditions attached to a bonus rate, or of the balance changing during
the month.

''';

  // 20261221 gjw An offset earns no interest, so its FY figure is the
  // loan interest it has saved since 1 July instead.

  String get _fyStr {
    if (!account.isOffset) return account.interestFYStr;
    final now = DateTime.now();
    final saved = PortfolioService.benefitSince(
      account,
      Account.fyStart(now),
      now,
    );
    return formatCurrencyAmount(saved, account.currency);
  }

  String get _fyHelp => account.isOffset
      ? '''

**Benefit this FY**

The home loan interest this offset has saved since 1 July (the current
financial year), from its balance and the loan rate recorded over that
time. An estimate only, and not added into any total income.

'''
      : '''

**Income this FY**

Total earned since 1 July (the current financial year) — interest
including any bonus interest, dividends for a shareholding, or
investment earnings for a superannuation fund.

''';

  String _changeHelp(bool unknown) {
    final basis = account.isShares
        ? 'the units held then, valued at the price recorded at the time, '
              'against the units held now at the latest price'
        : 'the balance at the start of the financial year against the '
              'balance now';
    final caveat = unknown
        ? '\n\nShown as — because there is not enough recorded history to '
              'value both ends of the comparison yet.'
        : '';
    return '''

**Change since 1 July**

The movement in value across the current financial year, comparing
$basis. Quoted in ${account.currency}: the exchange rate that applied on
1 July is not recorded, so converting would blend a real change with an
unknown currency movement.$caveat

''';
  }

  /// Tooltip for the normalised AUD figure, covering a shareholding
  /// (units times market price) and a foreign cash account.
  String _audHelp(Account account, String rateNote, double? price) {
    if (account.isShares) {
      final priced = price != null
          ? 'the latest price of '
                '${formatCurrencyAmount(price, account.currency)}'
          : 'the latest price';
      return '''

**Market value in AUD**

The units held valued at $priced, converted to AUD at the ECB daily
reference rate (frankfurter.app)$rateNote. Shown as — until a price
and rate have been fetched.

''';
    }
    return '''

**Normalised to AUD**

The balance converted to AUD at the ECB daily reference rate
(frankfurter.app)$rateNote. Shown as — when no rate has been fetched
yet.

''';
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final closed = account.isClosed;
    final last = account.lastEventDate;

    // Normalised value for foreign-currency accounts, when a rate is
    // available (ECB daily rates via ExchangeService). 20260729 gjw
    // A shareholding always shows its AUD value (it is units, not money,
    // in the main line); a foreign cash account shows one when converted.
    final showAud = account.isShares || account.currency != baseCurrency;
    final aud = showAud ? PortfolioService.audValue(account) : null;
    final price = PortfolioService.priceFor(account);
    final secondLine = _secondLine(price);
    final audRate = account.currency == baseCurrency
        ? null
        : ExchangeService.rateFromAud(account.currency);
    final rateNote = audRate != null
        ? ': A\$1 = ${currencySymbol(account.currency)}'
              '${audRate.toStringAsFixed(4)}'
        : '';

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: cs.outlineVariant),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 4, 10),
          // The change-since-1-July column only appears when the tile is
          // wide enough to carry it without crowding. 20260730 gjw
          child: LayoutBuilder(
            builder: (context, constraints) => Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Icon(
                    _leadingIcon,
                    size: 20,
                    color: closed ? cs.onSurfaceVariant : cs.primary,
                  ),
                ),
                const Gap(10),
                // Name, institution, note.
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              account.name,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (closed) ...[
                            const Gap(8),
                            Text(
                              'Closed',
                              style: TextStyle(
                                fontSize: 12,
                                color: cs.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ],
                      ),
                      if (account.institution != null &&
                          account.institution!.isNotEmpty)
                        Text(
                          '${account.institution} — ${account.type.label}',
                          style: TextStyle(
                            fontSize: 12,
                            color: cs.onSurfaceVariant,
                          ),
                        )
                      else
                        Text(
                          account.type.label,
                          style: TextStyle(
                            fontSize: 12,
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                      if (last != null)
                        MarkdownTooltip(
                          message: '''

  **Latest transaction**

  The date of the most recent entry in this account's history — tap
  the account to see the full transaction log.

  ''',
                          child: Text(
                            'Latest ${DateFormat('d MMM yyyy').format(last)}',
                            style: TextStyle(
                              fontSize: 12,
                              color: cs.onSurfaceVariant,
                            ),
                          ),
                        ),
                      if (account.note != null && account.note!.isNotEmpty)
                        Text(
                          account.note!,
                          style: TextStyle(
                            fontSize: 12,
                            color: cs.onSurfaceVariant,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                    ],
                  ),
                ),
                const Gap(10),
                if (constraints.maxWidth >= _wideTile) ...[
                  _changeColumn(context),
                  const Gap(14),
                ],
                // Balance, rate, interest FY.
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      account.holdingStr,
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: cs.primary,
                      ),
                    ),
                    if (showAud)
                      MarkdownTooltip(
                        message: _audHelp(account, rateNote, price),
                        child: Text(
                          aud != null ? '≈ A\$${formatMoney(aud)}' : '≈ A\$ —',
                          style: TextStyle(
                            fontSize: 12,
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                      ),
                    if (secondLine != null)
                      Text(
                        secondLine,
                        style: TextStyle(
                          fontSize: 12,
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                    MarkdownTooltip(
                      message: _fyHelp,
                      child: Text(
                        'FY $_fyStr',
                        style: TextStyle(
                          fontSize: 12,
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
                // Actions.
                MarkdownTooltip(
                  message: '''

**Record**

Record interest credited, a deposit, an interest rate change, or a
balance update for this account. Each is kept as a dated history
entry.

''',
                  child: IconButton(
                    icon: const Icon(Icons.add_card_outlined, size: 20),
                    onPressed: onRecord,
                  ),
                ),
                MarkdownTooltip(
                  message: '''

**Delete**

Delete this account and its entire history. Consider marking the
account as Closed instead to keep its history.

''',
                  child: IconButton(
                    icon: const Icon(Icons.delete_outline, size: 20),
                    onPressed: onDelete,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
