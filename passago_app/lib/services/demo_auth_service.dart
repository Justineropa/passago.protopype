import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

class DemoAccount {
  const DemoAccount({
    required this.id,
    required this.displayName,
    required this.bodyNumber,
    this.dailyQuota = 0,
    this.isDemo = true,
  });

  final String id;
  final String displayName;
  final String bodyNumber;
  final int dailyQuota;
  final bool isDemo;

  Map<String, dynamic> toJson() => {
        'id': id,
        'displayName': displayName,
        'bodyNumber': bodyNumber,
        'dailyQuota': dailyQuota,
        'isDemo': isDemo,
      };

  factory DemoAccount.fromJson(Map<String, dynamic> json) => DemoAccount(
        id: json['id'] as String,
        displayName: json['displayName'] as String,
        bodyNumber: json['bodyNumber'] as String,
        dailyQuota: json['dailyQuota'] as int? ?? 0,
        isDemo: json['isDemo'] as bool? ?? true,
      );
}

class DemoAuthService {
  static const accounts = <DemoAccount>[
    DemoAccount(
        id: 'driver_01', displayName: 'Demo Driver 1', bodyNumber: 'PG-001'),
    DemoAccount(
        id: 'driver_02', displayName: 'Demo Driver 2', bodyNumber: 'PG-002'),
    DemoAccount(
        id: 'driver_03', displayName: 'Demo Driver 3', bodyNumber: 'PG-003'),
    DemoAccount(
        id: 'driver_04', displayName: 'Demo Driver 4', bodyNumber: 'PG-004'),
    DemoAccount(
        id: 'driver_05', displayName: 'Demo Driver 5', bodyNumber: 'PG-005'),
    DemoAccount(
        id: 'driver_06', displayName: 'Demo Driver 6', bodyNumber: 'PG-006'),
  ];

  static const _accountsKey = 'passago_demo_accounts_v1';
  static const _selectedAccountKey = 'passago_demo_selected_account_v1';

  DemoAccount? _currentAccount;
  DemoAccount? get currentAccount => _currentAccount;

  Future<void> seedAccounts() async {
    final preferences = await SharedPreferences.getInstance();
    final seeded = {
      for (final account in accounts) account.id: account,
    }.values.map((account) => account.toJson()).toList();
    final saved = await preferences.setString(_accountsKey, jsonEncode(seeded));
    if (!saved) throw StateError('Could not seed the local demo accounts.');
  }

  Future<DemoAccount?> restoreSession() async {
    final preferences = await SharedPreferences.getInstance();
    final selectedId = preferences.getString(_selectedAccountKey);
    _currentAccount =
        accounts.where((account) => account.id == selectedId).firstOrNull;
    return _currentAccount;
  }

  Future<DemoAccount> signIn(
    String accountId, {
    DemoAccount? account,
  }) async {
    account ??= accounts.where((item) => item.id == accountId).firstOrNull;
    if (account == null) {
      throw ArgumentError.value(accountId, 'accountId', 'Unknown demo driver');
    }
    final preferences = await SharedPreferences.getInstance();
    final saved = await preferences.setString(_selectedAccountKey, account.id);
    if (!saved) throw StateError('Could not save the selected demo account.');
    _currentAccount = account;
    return account;
  }

  Future<void> signOut() async {
    final preferences = await SharedPreferences.getInstance();
    final removed = await preferences.remove(_selectedAccountKey);
    if (!removed && preferences.containsKey(_selectedAccountKey)) {
      throw StateError('Could not clear the selected demo account.');
    }
    _currentAccount = null;
  }
}

extension<T> on Iterable<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
