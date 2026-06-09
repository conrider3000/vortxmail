import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/account_model.dart';

class StorageService {
  static const _keyAccounts = 'user_accounts';

  Future<void> saveAccount(Account account) async {
    final prefs = await SharedPreferences.getInstance();
    List<Account> accounts = await getAccounts();
    accounts.add(account);
    await prefs.setString(_keyAccounts, jsonEncode(accounts.map((a) => a.toJson()).toList()));
  }

  Future<List<Account>> getAccounts() async {
    final prefs = await SharedPreferences.getInstance();
    final String? encoded = prefs.getString(_keyAccounts);
    if (encoded == null) return [];
    
    final List<dynamic> decoded = jsonDecode(encoded);
    return decoded.map((item) => Account.fromJson(item)).toList();
  }

  Future<void> updateAccounts(List<Account> accounts) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyAccounts, jsonEncode(accounts.map((a) => a.toJson()).toList()));
  }
}