/// Tests for PortfolioService — valuing cash and share accounts.
///
// Run: flutter test test/portfolio_service_test.dart

library;

import 'package:flutter_test/flutter_test.dart';

import 'package:foliopod/models/account.dart';
import 'package:foliopod/models/account_event.dart';
import 'package:foliopod/services/exchange_service.dart';
import 'package:foliopod/services/portfolio_service.dart';
import 'package:foliopod/services/price_service.dart';

void main() {
  setUp(() {
    // 1 AUD = 0.65 USD, so US$1 is about A$1.538.
    ExchangeService.setRatesForTesting({'USD': 0.65});
    PriceService.setQuotesForTesting({
      'MSFT': Quote(price: 400, currency: 'USD', fetched: DateTime.now()),
    });
  });

  tearDown(() {
    ExchangeService.setRatesForTesting(null);
    PriceService.setQuotesForTesting({});
  });

  Account shares({
    String symbol = 'MSFT',
    double units = 100,
    String currency = 'USD',
    double? manualPrice,
  }) => Account(
    name: 'Microsoft',
    type: AccountType.shares,
    symbol: symbol,
    currency: currency,
    currentBalance: units,
    manualPrice: manualPrice,
  );

  group('cash accounts', () {
    test('native value is the balance and AUD converts', () {
      final a = Account(name: 'Saver', currency: 'USD', currentBalance: 65);
      expect(PortfolioService.nativeValue(a), 65);
      expect(PortfolioService.audValue(a), closeTo(100, 1e-9));
      expect(PortfolioService.priceFor(a), isNull);
    });
  });

  group('benefitSince', () {
    final from = DateTime(2026, 7, 1);
    final to = DateTime(2027, 7, 1);

    Account offset() => Account.open(
      name: 'Offset',
      type: AccountType.offset,
      openingBalance: 10000,
      rate: 6,
      date: DateTime(2026, 1, 1),
    );

    test('a steady balance saves the loan rate over the year', () {
      // 10,000 at 6% over 365 days.
      expect(
        PortfolioService.benefitSince(offset(), from, to),
        closeTo(600, 1e-6),
      );
    });

    test('follows rate changes and balance updates part way', () {
      final a = offset()
          .applyEvent(
            AccountEvent(
              date: DateTime(2027, 1, 1),
              type: AccountEventType.rateChange,
              rate: 3,
            ),
          )
          .applyEvent(
            AccountEvent(
              date: DateTime(2027, 1, 1),
              type: AccountEventType.balanceUpdate,
              amount: 20000,
            ),
          );
      // 184 days of 10,000 at 6% then 181 days of 20,000 at 3%.
      final expected = 10000 * 0.06 * 184 / 365 + 20000 * 0.03 * 181 / 365;
      expect(
        PortfolioService.benefitSince(a, from, to),
        closeTo(expected, 1e-6),
      );
    });

    test('nothing is saved before the offset was opened', () {
      final a = Account.open(
        name: 'Offset',
        type: AccountType.offset,
        openingBalance: 10000,
        rate: 6,
        date: DateTime(2027, 1, 1),
      );
      expect(
        PortfolioService.benefitSince(a, from, to),
        closeTo(10000 * 0.06 * 181 / 365, 1e-6),
      );
    });

    test('is zero for an account that is not an offset', () {
      final a = Account.open(name: 'Saver', openingBalance: 10000, rate: 6);
      expect(PortfolioService.benefitSince(a, from, to), 0);
    });
  });

  group('estimatedMonthly', () {
    test('is a twelfth of the annual rate on the balance', () {
      final a = Account.open(
        name: 'Saver',
        openingBalance: 10000,
        rate: 4.35,
        date: DateTime(2026, 1, 1),
      );
      // 10,000 x 4.35% = 435 a year, so 36.25 a month.
      expect(PortfolioService.estimatedMonthly(a), closeTo(36.25, 1e-9));
    });

    test('is null when no rate has been supplied', () {
      final a = Account.open(
        name: 'Everyday',
        openingBalance: 10000,
        date: DateTime(2026, 1, 1),
      );
      expect(a.currentRate, 0);
      expect(PortfolioService.estimatedMonthly(a), isNull);
    });

    test('is null for a shareholding', () {
      expect(PortfolioService.estimatedMonthly(shares()), isNull);
    });

    test('works for a super fund with a crediting rate', () {
      final a = Account.open(
        name: 'Test Super',
        type: AccountType.superannuation,
        openingBalance: 120000,
        rate: 6.0,
        date: DateTime(2026, 1, 1),
      );
      expect(PortfolioService.estimatedMonthly(a), closeTo(600, 1e-9));
    });

    test('stays in the account currency, unconverted', () {
      final a = Account.open(
        name: 'US Saver',
        currency: 'USD',
        openingBalance: 1200,
        rate: 5.0,
        date: DateTime(2026, 1, 1),
      );
      // 5 a month in USD, not converted to AUD.
      expect(PortfolioService.estimatedMonthly(a), closeTo(5, 1e-9));
    });

    test('follows the balance and rate as entries are recorded', () {
      final a =
          Account.open(
            name: 'Saver',
            openingBalance: 10000,
            rate: 6.0,
            date: DateTime(2026, 1, 1),
          ).applyEvent(
            AccountEvent(
              date: DateTime(2026, 2, 1),
              type: AccountEventType.rateChange,
              rate: 3.0,
            ),
          );
      expect(PortfolioService.estimatedMonthly(a), closeTo(25, 1e-9));
    });
  });

  group('shareholdings', () {
    test('value is units times the market price, then in AUD', () {
      final a = shares();
      // 100 x US$400 = US$40,000 -> A$40,000 / 0.65.
      expect(PortfolioService.nativeValue(a), 40000);
      expect(PortfolioService.audValue(a), closeTo(40000 / 0.65, 1e-6));
    });

    test('a fetched price takes precedence over the fallback', () {
      expect(PortfolioService.priceFor(shares(manualPrice: 111)), 400);
    });

    test('the fallback price is used when no quote is available', () {
      PriceService.setQuotesForTesting({});
      final a = shares(manualPrice: 300);
      expect(PortfolioService.priceFor(a), 300);
      expect(PortfolioService.nativeValue(a), 30000);
    });

    test('no price at all leaves the value unknown', () {
      PriceService.setQuotesForTesting({});
      final a = shares();
      expect(PortfolioService.nativeValue(a), isNull);
      expect(PortfolioService.audValue(a), isNull);
    });

    test('an unavailable exchange rate leaves the AUD value unknown', () {
      ExchangeService.setRatesForTesting(null);
      expect(PortfolioService.nativeValue(shares()), 40000);
      expect(PortfolioService.audValue(shares()), isNull);
    });

    test('symbol lookup is case insensitive', () {
      expect(PortfolioService.priceFor(shares(symbol: 'msft')), 400);
    });

    test('an AUD holding needs no conversion', () {
      PriceService.setQuotesForTesting({
        'CBA.AX': Quote(price: 170, currency: 'AUD', fetched: DateTime.now()),
      });
      final a = shares(symbol: 'CBA.AX', units: 10, currency: 'AUD');
      expect(PortfolioService.audValue(a), 1700);
    });
  });
}
