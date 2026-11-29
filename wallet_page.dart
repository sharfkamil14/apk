import 'package:flutter/material.dart';

import 'api.dart';
import 'store.dart';
import 'ui.dart';

class WalletPage extends StatelessWidget {
  const WalletPage({super.key});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Store.i,
      builder: (context, _) {
        final s = Store.i;
        final bal = num2(s.balance?['balance'] ?? 0);
        final total = num2(s.balance?['total_earned'] ?? 0);
        final min = num2(s.balance?['min_withdraw'] ?? 100);

        return DefaultTabController(
          length: 2,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Кошелёк', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 14),
                    BalanceCard(balance: bal, total: total),
                    const SizedBox(height: 14),
                    FilledButton.icon(
                      onPressed: () => showWithdrawSheet(context),
                      icon: const Icon(Icons.north_east_rounded),
                      label: const Text('Вывести по СБП'),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Минимум ${rub(min)} · выплата на карту любого банка по номеру телефона, до 24 часов',
                      style: const TextStyle(color: AppColors.muted, fontSize: 13),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              const TabBar(
                indicatorColor: AppColors.gold,
                labelColor: AppColors.gold,
                unselectedLabelColor: AppColors.muted,
                dividerColor: Colors.transparent,
                tabs: [Tab(text: 'История'), Tab(text: 'Выплаты')],
              ),
              Expanded(
                child: TabBarView(
                  children: [
                    _HistoryList(items: s.history),
                    _WithdrawalsList(items: s.withdrawals),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _HistoryList extends StatelessWidget {
  final List<dynamic> items;
  const _HistoryList({required this.items});

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: Store.i.refresh,
      child: items.isEmpty
          ? ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: const [
                EmptyState(icon: Icons.receipt_long_outlined, text: 'Операций пока нет'),
              ],
            )
          : ListView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
              itemCount: items.length,
              itemBuilder: (_, i) => HistoryTile(Map<String, dynamic>.from(items[i] as Map)),
            ),
    );
  }
}

class _WithdrawalsList extends StatelessWidget {
  final List<dynamic> items;
  const _WithdrawalsList({required this.items});

  static const _statusNames = {
    'pending': 'В обработке',
    'approved': 'Выплачено',
    'rejected': 'Отклонено',
  };

  Color _statusColor(String s) {
    if (s == 'approved') return AppColors.green;
    if (s == 'rejected') return AppColors.red;
    return AppColors.gold;
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: Store.i.refresh,
      child: items.isEmpty
          ? ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: const [
                EmptyState(icon: Icons.account_balance_wallet_outlined, text: 'Заявок на вывод пока нет'),
              ],
            )
          : ListView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
              itemCount: items.length,
              itemBuilder: (_, i) {
                final w = Map<String, dynamic>.from(items[i] as Map);
                final status = w['status'].toString();
                final color = _statusColor(status);
                final note = (w['admin_note'] ?? '').toString();
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Panel(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                rub(num2(w['amount'])),
                                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: color.withAlpha(36),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                _statusNames[status] ?? status,
                                style: TextStyle(color: color, fontWeight: FontWeight.w700, fontSize: 12),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'СБП · ${w['bank'] ?? ''} · ${w['wallet']}',
                          style: const TextStyle(color: AppColors.muted, fontSize: 13),
                        ),
                        Text(
                          fmtDate(w['created_at']),
                          style: const TextStyle(color: AppColors.muted, fontSize: 13),
                        ),
                        if (status == 'rejected' && note.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text('Причина: $note', style: const TextStyle(color: AppColors.red, fontSize: 13)),
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }
}

Future<void> showWithdrawSheet(BuildContext context) async {
  final s = Store.i;
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    builder: (ctx) => _WithdrawSheet(
      min: num2(s.balance?['min_withdraw'] ?? 100),
      balance: num2(s.balance?['balance'] ?? 0),
    ),
  );
}

class _WithdrawSheet extends StatefulWidget {
  final double min;
  final double balance;
  const _WithdrawSheet({required this.min, required this.balance});

  @override
  State<_WithdrawSheet> createState() => _WithdrawSheetState();
}

class _WithdrawSheetState extends State<_WithdrawSheet> {
  static const _banks = ['Сбербанк', 'Т-Банк', 'Альфа-Банк', 'ВТБ', 'Райффайзен', 'Газпромбанк', 'Другой'];

  final _amount = TextEditingController();
  final _phone = TextEditingController();
  final _otherBank = TextEditingController();
  String? _bank;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _amount.dispose();
    _phone.dispose();
    _otherBank.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final amount = double.tryParse(_amount.text.replaceAll(',', '.').trim());
    if (amount == null || amount <= 0) {
      setState(() => _error = 'Введи сумму');
      return;
    }
    if (amount < widget.min) {
      setState(() => _error = 'Минимальная сумма ${rub(widget.min)}');
      return;
    }
    if (amount > widget.balance) {
      setState(() => _error = 'Недостаточно средств на балансе');
      return;
    }
    if (_phone.text.replaceAll(RegExp(r'\D'), '').length < 10) {
      setState(() => _error = 'Введи номер телефона для СБП');
      return;
    }
    final bank = _bank == 'Другой' ? _otherBank.text.trim() : _bank;
    if (bank == null || bank.length < 2) {
      setState(() => _error = 'Выбери банк');
      return;
    }

    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final msg = await Api.withdraw(amount, _phone.text.trim(), bank);
      navigator.pop();
      messenger.showSnackBar(SnackBar(content: Text(msg)));
      Store.i.refresh();
    } on ApiError catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Не удалось создать заявку');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('Вывод по СБП', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            Text(
              'Доступно ${rub(widget.balance)} · минимум ${rub(widget.min)}',
              style: const TextStyle(color: AppColors.muted),
            ),
            const SizedBox(height: 18),
            TextField(
              controller: _amount,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                hintText: 'Сумма, ₽',
                suffixIcon: TextButton(
                  onPressed: () => setState(() {
                    _amount.text = widget.balance.toStringAsFixed(2);
                  }),
                  child: const Text('Всё'),
                ),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                hintText: 'Телефон, привязанный к СБП: +7...',
                prefixIcon: Icon(Icons.phone_outlined),
              ),
            ),
            const SizedBox(height: 16),
            const Text('Банк получателя', style: TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final b in _banks)
                  ChoiceChip(
                    label: Text(b),
                    selected: _bank == b,
                    onSelected: (_) => setState(() => _bank = b),
                  ),
              ],
            ),
            if (_bank == 'Другой') ...[
              const SizedBox(height: 12),
              TextField(
                controller: _otherBank,
                decoration: const InputDecoration(hintText: 'Название банка'),
              ),
            ],
            const SizedBox(height: 16),
            if (_error != null) ErrorBanner(_error!),
            FilledButton(
              onPressed: _busy ? null : _submit,
              child: _busy
                  ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5))
                  : const Text('Создать заявку'),
            ),
          ],
        ),
      ),
    );
  }
}
