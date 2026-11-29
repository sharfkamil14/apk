import 'package:flutter/material.dart';

import 'ads_impl.dart';
import 'api.dart';
import 'auth_page.dart';
import 'earn_page.dart';
import 'home_page.dart';
import 'profile_page.dart';
import 'store.dart';
import 'wallet_page.dart';

class Shell extends StatefulWidget {
  const Shell({super.key});

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    Store.i.addListener(_onStore);
    Store.i.refresh();
    AdsService.init();
  }

  @override
  void dispose() {
    Store.i.removeListener(_onStore);
    super.dispose();
  }

  void _onStore() {
    if (Store.i.unauthorized) _logout();
  }

  Future<void> _logout() async {
    Store.i.clear();
    await Api.logout();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const AuthPage()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: IndexedStack(
          index: _tab,
          children: [
            HomePage(onTab: (i) => setState(() => _tab = i)),
            const EarnPage(),
            const WalletPage(),
            ProfilePage(onLogout: _logout),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home_rounded),
            label: 'Главная',
          ),
          NavigationDestination(
            icon: Icon(Icons.bolt_outlined),
            selectedIcon: Icon(Icons.bolt_rounded),
            label: 'Заработать',
          ),
          NavigationDestination(
            icon: Icon(Icons.account_balance_wallet_outlined),
            selectedIcon: Icon(Icons.account_balance_wallet_rounded),
            label: 'Кошелёк',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person_rounded),
            label: 'Профиль',
          ),
        ],
      ),
    );
  }
}
