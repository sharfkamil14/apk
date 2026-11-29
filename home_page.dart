import 'package:flutter/material.dart';

import 'store.dart';
import 'ui.dart';

class HomePage extends StatelessWidget {
  final void Function(int) onTab;
  const HomePage({super.key, required this.onTab});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Store.i,
      builder: (context, _) {
        final s = Store.i;
        final name = (s.balance?['username'] ?? '').toString();
        final bal = num2(s.balance?['balance'] ?? 0);
        final total = num2(s.balance?['total_earned'] ?? 0);
        final recent = s.history.take(5).toList();

        return RefreshIndicator(
          onRefresh: s.refresh,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Привет,', style: TextStyle(color: AppColors.muted)),
                        Text(
                          name.isEmpty ? '...' : name,
                          style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
                        ),
                      ],
                    ),
                  ),
                  CircleAvatar(
                    radius: 22,
                    backgroundColor: AppColors.surface2,
                    child: Text(
                      name.isEmpty ? '?' : name[0].toUpperCase(),
                      style: const TextStyle(color: AppColors.gold, fontWeight: FontWeight.w800, fontSize: 18),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              if (s.error != null) ErrorBanner(s.error!),
              if (s.loading && s.balance == null)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 60),
                  child: Center(child: CircularProgressIndicator()),
                )
              else ...[
                BalanceCard(balance: bal, total: total),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () => onTab(1),
                        icon: const Icon(Icons.bolt_rounded),
                        label: const Text('Заработать'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => onTab(2),
                        icon: const Icon(Icons.account_balance_wallet_outlined),
                        label: const Text('Вывести'),
                      ),
                    ),
                  ],
                ),
                const SectionTitle('Последние операции'),
                if (recent.isEmpty)
                  const EmptyState(
                    icon: Icons.receipt_long_outlined,
                    text: 'Пока пусто.\nВыполни первое задание, и оно появится здесь',
                  )
                else
                  Panel(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    child: Column(
                      children: [
                        for (final h in recent) HistoryTile(Map<String, dynamic>.from(h as Map)),
                      ],
                    ),
                  ),
              ],
            ],
          ),
        );
      },
    );
  }
}
