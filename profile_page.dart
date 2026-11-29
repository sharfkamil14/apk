import 'package:flutter/material.dart';

import 'store.dart';
import 'ui.dart';

class ProfilePage extends StatelessWidget {
  final Future<void> Function() onLogout;
  const ProfilePage({super.key, required this.onLogout});

  Widget _step(String n, String title, String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: AppColors.gold.withAlpha(40),
              shape: BoxShape.circle,
            ),
            child: Center(
              child: Text(n, style: const TextStyle(color: AppColors.gold, fontWeight: FontWeight.w800)),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 2),
                Text(text, style: const TextStyle(color: AppColors.muted, fontSize: 13)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Store.i,
      builder: (context, _) {
        final s = Store.i;
        final name = (s.balance?['username'] ?? '').toString();
        final total = num2(s.balance?['total_earned'] ?? 0);

        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          children: [
            const Text('Профиль', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800)),
            const SizedBox(height: 18),
            Panel(
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 28,
                    backgroundColor: AppColors.surface2,
                    child: Text(
                      name.isEmpty ? '?' : name[0].toUpperCase(),
                      style: const TextStyle(color: AppColors.gold, fontWeight: FontWeight.w800, fontSize: 24),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name.isEmpty ? '...' : name,
                          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Заработано всего: ${rub(total)}',
                          style: const TextStyle(color: AppColors.muted),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SectionTitle('Как это работает'),
            Panel(
              child: Column(
                children: [
                  _step('1', 'Выполняй задания', 'Опросы, офферы и реклама на вкладке «Заработать».'),
                  _step('2', 'Деньги приходят сами', 'Награда зачисляется после подтверждения сервисом, обычно в течение нескольких минут.'),
                  _step('3', 'Выводи по СБП', 'Заявка обрабатывается вручную, выплата до 24 часов на любой банк.'),
                ],
              ),
            ),
            const SizedBox(height: 24),
            OutlinedButton.icon(
              onPressed: onLogout,
              icon: const Icon(Icons.logout_rounded),
              label: const Text('Выйти из аккаунта'),
            ),
            const SizedBox(height: 16),
            const Center(
              child: Text('SharflikCoin 2.0', style: TextStyle(color: AppColors.muted, fontSize: 12)),
            ),
          ],
        );
      },
    );
  }
}
