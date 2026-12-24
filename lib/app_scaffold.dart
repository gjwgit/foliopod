/// AppScaffold — SolidScaffold with nav for FolioPod.
///
// Time-stamp: <Sunday 2026-10-25 20:49:40 +1100 Graham Williams>
///
/// Copyright (C) 2026, Togaware Pty Ltd
///
/// Licensed under the GNU General Public License, Version 3

library;

import 'dart:async' show unawaited;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:solidpod/solidpod.dart';
import 'package:solidui/solidui.dart';

import 'package:foliopod/constants/app.dart';
import 'package:foliopod/screens/accounts_screen.dart';
import 'package:foliopod/screens/history_screen.dart';
import 'package:foliopod/screens/import_screen.dart';
import 'package:foliopod/services/app_provider.dart'
    show AppProvider, StartupPhase;
import 'package:foliopod/services/exchange_service.dart';
import 'package:foliopod/services/pod_login_record.dart';
import 'package:foliopod/services/price_service.dart';
import 'package:foliopod/widgets/pod_refresh_action.dart';

class AppScaffold extends StatefulWidget {
  const AppScaffold({super.key});

  @override
  State<AppScaffold> createState() => _AppScaffoldState();
}

class _AppScaffoldState extends State<AppScaffold> {
  bool _isKeySaved = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _initKeys());
  }

  Future<void> _initKeys() async {
    final provider = context.read<AppProvider>();

    // Load cached exchange rates and refresh them when stale, without
    // holding up startup — foreign balances show ≈ A\$ — until rates
    // arrive. 20260729 gjw

    unawaited(
      ExchangeService.init().then((_) {
        if (mounted) setState(() {});
      }),
    );
    unawaited(
      PriceService.init().then((_) {
        if (mounted) setState(() {});
      }),
    );

    // 20261223 gjw Runs again each time the app is pushed over the login
    // page, so a login (or logout) from within the app lands here too. Logged
    // out, or with the security key declined, the accounts live on this
    // device; with a key in hand they live on the Pod, and load() merges the
    // device accounts in.

    // 20261224 gjw Not yet known whether there is a Pod to unlock, so the
    // overlay first says only that the data is loading. See below.

    provider.setStartupPhase(StartupPhase.loading);
    try {
      var onPod = false;
      try {
        onPod = await isUserLoggedIn();
      } on Object catch (e) {
        debugPrint('[AppScaffold] login state unknown, using device: $e');
      }

      // 20261223 gjw From now on, start-up shows the login page whenever the
      // saved session cannot be restored. Recorded before the security key
      // is asked for: a login whose key was declined is a login all the same.

      if (onPod) await PodLoginRecord.note();

      // 20261224 gjw Only with a Pod login is there a Pod to unlock. Without
      // one the data comes from this device, and the overlay keeps saying
      // that it is loading.

      if (onPod) provider.setStartupPhase(StartupPhase.unlocking);
      if (onPod) {
        if (!mounted) return;

        // 20261002 gjw Cancel on the security key prompt is not an error, and
        // must not be treated as success. getKeyFromUserIfRequired returns
        // false when the prompt was dismissed, and the Pod is then not read
        // with no key to decrypt it. The key can still be entered from the
        // status bar.

        onPod = await getKeyFromUserIfRequired(context, widget);
        if (!mounted) return;
        setState(() => _isKeySaved = onPod);
      }
      if (!mounted) return;
      provider.setOnPod(onPod);
      provider.setStartupPhase(StartupPhase.loading);
      await provider.load();

      // Prices for whatever shareholdings were loaded, in the background
      // so a slow or blocked provider never delays the app. 20260729 gjw

      unawaited(
        PriceService.refresh(provider.heldSymbols).then((updated) {
          if (updated == 0 || !mounted) return;
          _recordPrices(provider);
        }),
      );
    } on Exception catch (e) {
      debugPrint('[AppScaffold] key/load error: $e');
    } finally {
      provider.setStartupPhase(StartupPhase.ready);
    }
  }

  /// Add a price-update entry for any holding whose price has moved and
  /// save the result, so the history carries the price series.
  /// 20260730 gjw
  Future<void> _recordPrices(AppProvider provider) async {
    final recorded = provider.recordPriceUpdates();

    // The price save is fired from a background refresh, so nothing reads the
    // error it returns and a failed write looks to the user like a success.
    // Watch it while still awaiting it, so the refresh action keeps waiting
    // for the write as before. 20260808 gjw

    if (recorded > 0) {
      final save = provider.saveToPod();
      SolidWriteFailures.watch(save, during: 'saving updated prices');
      await save;
    }
    if (mounted) setState(() {});
  }

  /// Reload the accounts from the Pod and refresh the market prices and
  /// exchange rates alongside. The returned flag reports whether the Pod
  /// data itself changed, which is what the refresh action reports.
  /// 20260729 gjw
  ///
  /// 20261223 gjw Off the Pod there is nothing to reload, so only the prices
  /// and rates are refreshed, and no change is reported.
  Future<bool> _refreshAll() async {
    final provider = context.read<AppProvider>();
    final changed = provider.onPod && await provider.refreshFromPod();
    await ExchangeService.refresh();
    await PriceService.refresh(provider.heldSymbols, force: true);
    await _recordPrices(provider);
    return changed;
  }

  @override
  Widget build(BuildContext context) {
    final onPod = context.watch<AppProvider>().onPod;
    return SolidScaffold(
      showLogout: false,
      showLogin: false,
      themeToggle: const SolidThemeToggleConfig(enabled: true),
      aboutConfig: const SolidAboutConfig(
        applicationName: appName,
        applicationIcon: Icon(Icons.account_balance, size: 64),
        applicationLegalese: '© 2026 Togaware Pty Ltd',
        text: aboutText,
        docsUrl: 'https://gjwgit.github.io/foliopod',
      ),
      appBar: SolidAppBarConfig(
        title: appName,
        versionConfig: const SolidVersionConfig(
          changelogUrl:
              'https://github.com/gjwgit/foliopod/blob/dev/CHANGELOG.md',
        ),
        actions: [
          buildPodRefreshAction(
            context: context,
            onRefresh: _refreshAll,
            onPod: onPod,
          ),
        ],
      ),
      menu: [
        const SolidMenuItem(
          title: 'Accounts',
          icon: Icons.account_balance,
          tooltip:
              '**Accounts**\n\n'
              'Your bank accounts with current balance, interest rate, and '
              'interest earned this financial year.',
          child: AccountsScreen(),
        ),
        const SolidMenuItem(
          title: 'Export/Import',
          icon: Icons.import_export,
          tooltip:
              '**Export/Import**\n\n'
              'Save a complete JSON backup of all your accounts and their '
              'histories, or restore from a previously saved backup.',
          child: ImportScreen(),
        ),
        const SolidMenuItem(
          title: 'History',
          icon: Icons.history,
          tooltip:
              '**History**\n\n'
              'Every recorded change across all accounts — interest and '
              'deposits credited, rate changes, and balance updates — with '
              'the date each was recorded.',
          child: HistoryScreen(),
        ),
      ],
      statusBar: SolidStatusBarConfig(
        loginStatus: const SolidLoginStatus(),
        serverInfo: const SolidServerInfo(
          serverUri: SolidConfig.defaultServerUrl,
        ),
        securityKeyStatus: SolidSecurityKeyStatus(
          isKeySaved: _isKeySaved,
          title: 'FolioPod Security Keys',
          onKeyStatusChanged: (hasKey) {
            final was = _isKeySaved;
            setState(() => _isKeySaved = hasKey);

            // 20261223 gjw A key entered later, after it was declined at
            // startup, moves the accounts from the device to the Pod. A key
            // can outlive a logout, so the login is checked as well.

            if (hasKey && !was) {
              final provider = context.read<AppProvider>();
              isUserLoggedIn().then((loggedIn) {
                if (loggedIn) provider.setOnPod(true);
                provider.load();
              });
            }
          },
        ),
      ),
    );
  }
}
