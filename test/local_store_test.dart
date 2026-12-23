/// Tests for keeping accounts on the device until a Pod login.
///
/// The Pod side (and the save to it at the first login) needs a live Pod and
/// is left to manual testing; these cover the device store, the merge rule,
/// and the provider's use of the store while logged out.
///
library;

// Run: flutter test test/local_store_test.dart

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:foliopod/models/account.dart';
import 'package:foliopod/services/app_provider.dart';
import 'package:foliopod/services/local_store.dart';
import 'package:foliopod/services/pod_login_record.dart';
import 'package:foliopod/utils/merge_local_accounts.dart';

Account _account(String name, {double balance = 1000}) => Account.open(
  name: name,
  openingBalance: balance,
  rate: 4.0,
  date: DateTime(2026, 12, 23),
);

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('LocalStore', () {
    test('loads an empty list when nothing is saved', () async {
      expect(await LocalStore.load(), isEmpty);
    });

    test('round-trips the accounts with their histories and clears', () async {
      final saver = _account('Saver');
      await LocalStore.save([saver, _account('Everyday', balance: 50)]);
      final loaded = await LocalStore.load();

      expect(loaded.map((a) => a.name), ['Saver', 'Everyday']);
      expect(loaded.first.id, saver.id);
      expect(loaded.first.currentBalance, 1000);
      expect(loaded.first.events, hasLength(saver.events.length));

      await LocalStore.clear();

      expect(await LocalStore.load(), isEmpty);
    });

    test('unreadable data loads as empty', () async {
      SharedPreferences.setMockInitialValues({'local_accounts': 'not json'});

      expect(await LocalStore.load(), isEmpty);
    });
  });

  group('mergeLocalAccounts', () {
    test('adds the device accounts after the Pod accounts', () {
      final pod = [_account('Pod')];
      final local = [_account('Device')];
      final (merged, added) = mergeLocalAccounts(pod, local);

      expect(merged.map((a) => a.name), ['Pod', 'Device']);
      expect(added, 1);
    });

    test('the Pod copy wins for an account the Pod already has', () {
      final shared = _account('Saver');
      final pod = [shared.copyWith(name: 'On Pod')];
      final local = [shared.copyWith(name: 'On device'), _account('Other')];
      final (merged, added) = mergeLocalAccounts(pod, local);

      expect(merged.map((a) => a.name), ['On Pod', 'Other']);
      expect(added, 1);
    });

    test('accounts sharing only a name are both kept', () {
      final (merged, added) = mergeLocalAccounts(
        [_account('Saver')],
        [_account('Saver')],
      );

      expect(merged, hasLength(2));
      expect(added, 1);
    });

    test('nothing on the device adds nothing', () {
      final (merged, added) = mergeLocalAccounts([_account('Pod')], []);

      expect(merged, hasLength(1));
      expect(added, 0);
    });
  });

  group('AppProvider logged out', () {
    test('starts on the device, not the Pod', () {
      expect(AppProvider().onPod, isFalse);
    });

    test('saves to the device and loads back', () async {
      final provider = AppProvider()
        ..addAccount(_account('Saver'))
        ..addAccount(_account('Everyday'));

      expect(await provider.saveToPod(), isNull);

      final reloaded = AppProvider();
      await reloaded.load();

      expect(reloaded.error, isNull);
      expect(reloaded.openAccounts.map((a) => a.name), ['Everyday', 'Saver']);
    });

    test('refresh reloads from the device', () async {
      await LocalStore.save([_account('Saver')]);
      final provider = AppProvider();

      expect(await provider.refreshFromPod(), isTrue);
      expect(await provider.refreshFromPod(), isFalse);
    });
  });

  group('PodLoginRecord', () {
    test('is unseen until noted, then seen', () async {
      expect(await PodLoginRecord.seen(), isFalse);

      await PodLoginRecord.note();

      expect(await PodLoginRecord.seen(), isTrue);
    });
  });

  // 20261224 gjw A Pod that has not been read is never written: the list in
  // memory may be empty, and saving it would replace the Pod's accounts.

  group('AppProvider on an unread Pod', () {
    test('refuses to save, leaving the Pod alone', () async {
      final provider = AppProvider()..setOnPod(true);
      final err = await provider.saveToPod();
      expect(err, contains('not been read from your Pod'));
      expect(provider.error, err);
    });
  });
}
