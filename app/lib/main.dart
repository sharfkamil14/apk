import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

// Задаются при сборке: --dart-define=API_URL=https://api.example.com
const apiUrl = String.fromEnvironment('API_URL', defaultValue: 'https://example.com');
const bitlabsToken = String.fromEnvironment('BITLABS_TOKEN', defaultValue: '');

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
    final headers = {
      'Content-Type': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
    };
    try {
      final r = method == 'POST'
          ? await http.post(uri, headers: headers, body: jsonEncode(body ?? {}))
          : await http.get(uri, headers: headers);
      final data = r.body.isEmpty ? null : jsonDecode(r.body);
      if (r.statusCode >= 400) {
        throw ApiError(data is Map && data['error'] != null
            ? data['error'].toString()
            : 'Ошибка ${r.statusCode}', r.statusCode);
      }
      return data;
    } on ApiError {
      rethrow;
    } catch (_) {
      throw ApiError('Нет связи с сервером', 0);
    }
  }

  static Future<void> auth(String path, String username, String password) async {
    final d = await _req('POST', path, {'username': username, 'password': password});
    await _save(d['token'], d['user']['id']);
  }

  static Future<Map<String, dynamic>> balance() async =>
      Map<String, dynamic>.from(await _req('GET', '/api/wallet/balance'));

  static Future<List<dynamic>> history() async => await _req('GET', '/api/wallet/history');

  static Future<List<dynamic>> withdrawals() async => await _req('GET', '/api/wallet/withdrawals');

  static Future<String> withdraw(double amount, String method, String wallet) async {
    final d = await _req('POST', '/api/wallet/withdraw',
        {'amount': amount, 'method': method, 'wallet': wallet});
    return d['message'] ?? 'Заявка создана';
  }
}

class ApiError implements Exception {
  final String message;
  final int status;
  ApiError(this.message, this.status);
  @override
  String toString() => message;
}

double num2(dynamic v) => double.tryParse(v.toString()) ?? 0;

String fmtDate(dynamic s) =>
    s == null ? '' : s.toString().replaceFirst('T', ' ').split('.').first;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Api.load();
  runApp(const SharflikApp());
}

class SharflikApp extends StatelessWidget {
  const SharflikApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SharflikCoin',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFFF5A623)),
      ),
      home: Api.token == null ? const AuthPage() : const HomePage(),
    );
  }
}

class AuthPage extends StatefulWidget {
  const AuthPage({super.key});

  @override
  State<AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends State<AuthPage> {
  final _user = TextEditingController();
  final _pass = TextEditingController();
  bool _register = false;
  bool _busy = false;
  String? _error;

  Future<void> _submit() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await Api.auth(_register ? '/api/auth/register' : '/api/auth/login',
          _user.text.trim(), _pass.text);
      if (!mounted) return;
      Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const HomePage()));
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('🪙', style: TextStyle(fontSize: 64)),
                const SizedBox(height: 8),
                Text('SharflikCoin', style: Theme.of(context).textTheme.headlineMedium),
                const SizedBox(height: 24),
                TextField(
                  controller: _user,
                  decoration: const InputDecoration(labelText: 'Логин', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _pass,
                  obscureText: true,
                  decoration: const InputDecoration(labelText: 'Пароль', border: OutlineInputBorder()),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
                ],
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: _busy ? null : _submit,
                    child: Text(_busy ? '...' : (_register ? 'Зарегистрироваться' : 'Войти')),
                  ),
                ),
                TextButton(
                  onPressed: () => setState(() => _register = !_register),
                  child: Text(_register ? 'Уже есть аккаунт? Войти' : 'Нет аккаунта? Регистрация'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  Map<String, dynamic>? _bal;
  List<dynamic> _hist = [];
  List<dynamic> _wd = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final r = await Future.wait([Api.balance(), Api.history(), Api.withdrawals()]);
      setState(() {
        _bal = r[0] as Map<String, dynamic>;
        _hist = r[1] as List<dynamic>;
        _wd = r[2] as List<dynamic>;
      });
    } on ApiError catch (e) {
      if (e.status == 401) return _logout();
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _logout() async {
    await Api.logout();
    if (!mounted) return;
    Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const AuthPage()));
  }

  Future<void> _earn() async {
    if (bitlabsToken.isEmpty) {
      _snack('Офферволл не настроен (BITLABS_TOKEN)');
      return;
    }
    final url = Uri.parse('https://web.bitlabs.ai/?uid=${Api.userId}&token=$bitlabsToken');
    final ok = await launchUrl(url, mode: LaunchMode.externalApplication);
    if (!ok) _snack('Не удалось открыть страницу заданий');
  }

  void _snack(String s) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s)));

  Future<void> _withdrawDialog() async {
    final amount = TextEditingController();
    final wallet = TextEditingController();
    String method = 'USDT';
    String? err;
    bool busy = false;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: const Text('Вывод средств'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: amount,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Сумма'),
                ),
                DropdownButtonFormField<String>(
                  value: method,
                  items: const ['USDT', 'PayPal', 'Карта']
                      .map((m) => DropdownMenuItem(value: m, child: Text(m)))
                      .toList(),
                  onChanged: (v) => setD(() => method = v ?? method),
                  decoration: const InputDecoration(labelText: 'Метод'),
                ),
                TextField(
                  controller: wallet,
                  decoration: const InputDecoration(labelText: 'Кошелёк / реквизиты'),
                ),
                if (err != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(err!, style: TextStyle(color: Theme.of(ctx).colorScheme.error)),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Отмена')),
            FilledButton(
              onPressed: busy
                  ? null
                  : () async {
                      final a = double.tryParse(amount.text.replaceAll(',', '.'));
                      if (a == null || a <= 0) {
                        setD(() => err = 'Введи сумму');
                        return;
                      }
                      setD(() {
                        busy = true;
                        err = null;
                      });
                      try {
                        final msg = await Api.withdraw(a, method, wallet.text.trim());
                        if (ctx.mounted) Navigator.pop(ctx);
                        _snack(msg);
                        _load();
                      } catch (e) {
                        setD(() {
                          err = e.toString();
                          busy = false;
                        });
                      }
                    },
              child: const Text('Вывести'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('SharflikCoin'),
          actions: [
            IconButton(onPressed: _load, icon: const Icon(Icons.refresh)),
            IconButton(onPressed: _logout, icon: const Icon(Icons.logout)),
          ],
          bottom: const TabBar(tabs: [Tab(text: 'История'), Tab(text: 'Выводы')]),
        ),
        body: _loading && _bal == null
            ? const Center(child: CircularProgressIndicator())
            : Column(
                children: [
                  if (_error != null)
                    Container(
                      width: double.infinity,
                      color: Theme.of(context).colorScheme.errorContainer,
                      padding: const EdgeInsets.all(8),
                      child: Text(_error!),
                    ),
                  _balanceCard(),
                  Expanded(
                    child: TabBarView(children: [_historyList(), _withdrawalsList()]),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _balanceCard() {
    final b = num2(_bal?['balance'] ?? 0).toStringAsFixed(2);
    final t = num2(_bal?['total_earned'] ?? 0).toStringAsFixed(2);
    return Card(
      margin: const EdgeInsets.all(16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Text('Баланс', style: Theme.of(context).textTheme.labelLarge),
            Text('$b 🪙', style: Theme.of(context).textTheme.displaySmall),
            Text('Всего заработано: $t'),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _earn,
                    icon: const Icon(Icons.bolt),
                    label: const Text('Заработать'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _withdrawDialog,
                    icon: const Icon(Icons.account_balance_wallet),
                    label: const Text('Вывести'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  static const _typeNames = {
    'reward': 'Начисление',
    'reversal': 'Отмена начисления',
    'withdrawal': 'Заявка на вывод',
    'refund': 'Возврат',
  };

  Widget _historyList() {
    if (_hist.isEmpty) return const Center(child: Text('Пока пусто'));
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.separated(
        itemCount: _hist.length,
        separatorBuilder: (_, __) => const Divider(height: 1),
        itemBuilder: (_, i) {
          final h = _hist[i];
          final a = num2(h['amount']);
          return ListTile(
            title: Text(_typeNames[h['type']] ?? h['type'].toString()),
            subtitle: Text(fmtDate(h['created_at'])),
            trailing: Text(
              '${a >= 0 ? '+' : ''}${a.toStringAsFixed(2)}',
              style: TextStyle(
                  fontWeight: FontWeight.bold, color: a >= 0 ? Colors.green : Colors.red),
            ),
          );
        },
      ),
    );
  }

  Widget _withdrawalsList() {
    if (_wd.isEmpty) return const Center(child: Text('Заявок нет'));
    const statuses = {
      'pending': 'В обработке',
      'approved': 'Выплачено',
      'rejected': 'Отклонено',
    };
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.separated(
        itemCount: _wd.length,
        separatorBuilder: (_, __) => const Divider(height: 1),
        itemBuilder: (_, i) {
          final w = _wd[i];
          return ListTile(
            title: Text('${num2(w['amount']).toStringAsFixed(2)} · ${w['method']}'),
            subtitle: Text('${w['wallet']}\n${fmtDate(w['created_at'])}'),
            isThreeLine: true,
            trailing: Text(statuses[w['status']] ?? w['status'].toString()),
          );
        },
      ),
    );
  }
}
