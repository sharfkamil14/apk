import 'package:flutter/foundation.dart';

import 'api.dart';

/// Общее состояние приложения: баланс, история, выплаты, настройки заработка.
class Store extends ChangeNotifier {
  Store._();
  static final Store i = Store._();

  Map<String, dynamic>? balance;
  List<dynamic> history = [];
  List<dynamic> withdrawals = [];
  Map<String, dynamic>? earn;

  bool loading = false;
  bool unauthorized = false;
  String? error;

  Future<void> refresh() async {
    loading = true;
    error = null;
    notifyListeners();
    try {
      final r = await Future.wait<dynamic>([
        Api.balance(),
        Api.history(),
        Api.withdrawals(),
        Api.earn(),
      ]);
      balance = r[0] as Map<String, dynamic>;
      history = r[1] as List<dynamic>;
      withdrawals = r[2] as List<dynamic>;
      earn = r[3] as Map<String, dynamic>;
    } on ApiError catch (e) {
      if (e.status == 401) {
        unauthorized = true;
      } else {
        error = e.message;
      }
    } catch (_) {
      error = 'Что-то пошло не так';
    }
    loading = false;
    notifyListeners();
  }

  void clear() {
    balance = null;
    history = [];
    withdrawals = [];
    earn = null;
    error = null;
    unauthorized = false;
    loading = false;
  }
}
