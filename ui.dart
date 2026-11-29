import 'package:flutter/material.dart';

class AppColors {
  static const bg = Color(0xFF0E0F14);
  static const surface = Color(0xFF171923);
  static const surface2 = Color(0xFF1F2230);
  static const gold = Color(0xFFF5B83D);
  static const ink = Color(0xFF241A00);
  static const green = Color(0xFF3DDC97);
  static const red = Color(0xFFFF6B81);
  static const text = Color(0xFFEDEEF3);
  static const muted = Color(0xFF9AA0B4);
}

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.gold,
    brightness: Brightness.dark,
  ).copyWith(
    primary: AppColors.gold,
    onPrimary: AppColors.ink,
    surface: AppColors.surface,
    error: AppColors.red,
  );

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: AppColors.bg,
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.surface2,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.gold, width: 1.5),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(52),
        foregroundColor: AppColors.text,
        side: const BorderSide(color: Color(0xFF343850)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
      ),
    ),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
  );
}

// ---------- Форматирование ----------

double num2(dynamic v) => double.tryParse(v.toString()) ?? 0;

String rub(num v, {bool sign = false}) {
  final neg = v < 0;
  final parts = v.abs().toStringAsFixed(2).split('.');
  final whole = parts[0].replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (m) => ' ');
  final s = '$whole,${parts[1]} ₽';
  if (neg) return '−$s';
  return sign ? '+$s' : s;
}

String fmtDate(dynamic s) {
  if (s == null) return '';
  final d = DateTime.tryParse(s.toString());
  if (d == null) return s.toString();
  final l = d.toLocal();
  String t(int n) => n.toString().padLeft(2, '0');
  return '${t(l.day)}.${t(l.month)} в ${t(l.hour)}:${t(l.minute)}';
}

// ---------- Общие виджеты ----------

class Panel extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color? color;

  const Panel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color ?? AppColors.surface,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

class SectionTitle extends StatelessWidget {
  final String text;
  const SectionTitle(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 24, bottom: 10, left: 4),
      child: Text(
        text,
        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: AppColors.text),
      ),
    );
  }
}

class IconBadge extends StatelessWidget {
  final IconData icon;
  final Color color;
  const IconBadge(this.icon, this.color, {super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 46,
      height: 46,
      decoration: BoxDecoration(
        color: color.withAlpha(36),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Icon(icon, color: color, size: 24),
    );
  }
}

class BalanceCard extends StatelessWidget {
  final double balance;
  final double total;
  const BalanceCard({super.key, required this.balance, required this.total});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFF8CB62), Color(0xFFE59A1B)],
        ),
        boxShadow: const [
          BoxShadow(color: Color(0x55F5B83D), blurRadius: 30, offset: Offset(0, 12)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Баланс',
            style: TextStyle(color: Color(0xB3241A00), fontWeight: FontWeight.w600, fontSize: 15),
          ),
          const SizedBox(height: 6),
          Text(
            rub(balance),
            style: const TextStyle(color: AppColors.ink, fontSize: 40, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0x26241A00),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              'Всего заработано · ${rub(total)}',
              style: const TextStyle(color: AppColors.ink, fontWeight: FontWeight.w600, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}

class ErrorBanner extends StatelessWidget {
  final String text;
  const ErrorBanner(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.red.withAlpha(32),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(text, style: const TextStyle(color: AppColors.red)),
    );
  }
}

class EmptyState extends StatelessWidget {
  final IconData icon;
  final String text;
  const EmptyState({super.key, required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 32),
      child: Center(
        child: Column(
          children: [
            Icon(icon, size: 40, color: AppColors.muted),
            const SizedBox(height: 10),
            Text(text, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.muted)),
          ],
        ),
      ),
    );
  }
}

/// Строка истории операций
class HistoryTile extends StatelessWidget {
  final Map<String, dynamic> item;
  const HistoryTile(this.item, {super.key});

  static const _names = {
    'reward': 'Награда за задание',
    'ad': 'Просмотр рекламы',
    'reversal': 'Отмена начисления',
    'withdrawal': 'Заявка на вывод',
    'refund': 'Возврат средств',
  };

  static const _sources = {
    'bitlabs': 'BitLabs',
    'ads': 'Реклама',
    'sbp': 'СБП',
  };

  @override
  Widget build(BuildContext context) {
    final type = item['type'].toString();
    final amount = num2(item['amount']);
    final source = item['source'].toString();

    IconData icon;
    Color color;
    switch (type) {
      case 'ad':
        icon = Icons.play_circle_rounded;
        color = AppColors.gold;
        break;
      case 'reversal':
        icon = Icons.undo_rounded;
        color = AppColors.red;
        break;
      case 'withdrawal':
        icon = Icons.north_east_rounded;
        color = AppColors.red;
        break;
      case 'refund':
        icon = Icons.replay_rounded;
        color = AppColors.green;
        break;
      default:
        icon = Icons.bolt_rounded;
        color = AppColors.green;
    }

    final sourceName = _sources[source] ?? (source.isEmpty ? '' : source[0].toUpperCase() + source.substring(1));

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          IconBadge(icon, color),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _names[type] ?? type,
                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
                ),
                const SizedBox(height: 2),
                Text(
                  '$sourceName · ${fmtDate(item['created_at'])}',
                  style: const TextStyle(color: AppColors.muted, fontSize: 13),
                ),
              ],
            ),
          ),
          Text(
            rub(amount, sign: true),
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 16,
              color: amount >= 0 ? AppColors.green : AppColors.red,
            ),
          ),
        ],
      ),
    );
  }
}
