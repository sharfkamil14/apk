import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

// Задаётся при сборке: --dart-define=API_URL=https://...
const apiUrl = String.fromEnvironment('API_URL', defaultValue: 'https://example.com');

class ApiError implements Exception {
  final String message;
  final int status;
  ApiError(this.message, this.status);

  @override
  String toString() => message;
}

class Api {
  static String? token;
  static int? userId;

  static Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    token = p.getString('token');
    userId = p.getInt('userId');
  }

  static Future<void> _save(String t, int id) async {
    token = t;
    userId = id;
    final p = await SharedPreferences.getInstance();
    await p.setString('token', t);
    await p.setInt('userId', id);
  }

  static Future<void> logout() async {
    token = null;
    userId = null;
    final p = await SharedPreferences.getInstance();
    await p.clear();
  }

  static Future<dynamic> _req(String method, String path, [Map<String, dynamic>? body]) async {
    final uri = Uri.parse('$apiUrl$path');
    final headers = <String, String>{
      'Content-Type': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
    };

    http.Response r;
    try {
      final f = method == 'POST'
          ? http.post(uri, headers: headers, body: jsonEncode(body ?? {}))
          : http.get(uri, headers: headers);
      // Бесплатный сервер может просыпаться до минуты
      r = await f.timeout(const Duration(seconds: 75));
    } on TimeoutException {
      throw ApiError('Сервер долго отвечает. Попробуй ещё раз через минуту', 0);
    } catch (_) {
      throw ApiError('Нет связи с сервером. Проверь интернет или VPN', 0);
    }

    dynamic data;
    try {
      data = r.body.isEmpty ? null : jsonDecode(r.body);
    } catch (_) {
      data = null;
    }

    if (r.statusCode >= 400) {
      final msg = (data is Map && data['error'] != null) ? data['error'].toString() : 'Ошибка ${r.statusCode}';
      throw ApiError(msg, r.statusCode);
    }
    return data;
  }

  static Future<void> auth(String path, String username, String password) async {
    final d = await _req('POST', path, {'username': username, 'password': password});
    await _save(d['token'] as String, d['user']['id'] as int);
  }

  static Future<Map<String, dynamic>> balance() async =>
      Map<String, dynamic>.from(await _req('GET', '/api/wallet/balance') as Map);

  static Future<List<dynamic>> history() async =>
      List<dynamic>.from(await _req('GET', '/api/wallet/history') as List);

  static Future<List<dynamic>> withdrawals() async =>
      List<dynamic>.from(await _req('GET', '/api/wallet/withdrawals') as List);

  static Future<Map<String, dynamic>> earn() async =>
      Map<String, dynamic>.from(await _req('GET', '/api/earn') as Map);

  static Future<Map<String, dynamic>> adStart() async =>
      Map<String, dynamic>.from(await _req('POST', '/api/ads/start') as Map);

  static Future<Map<String, dynamic>> adClaim(String token) async =>
      Map<String, dynamic>.from(await _req('POST', '/api/ads/claim', {'token': token}) as Map);

  static Future<String> withdraw(double amount, String phone, String bank) async {
    final d = await _req('POST', '/api/wallet/withdraw', {'amount': amount, 'phone': phone, 'bank': bank});
    return (d['message'] ?? 'Заявка создана').toString();
  }
}
