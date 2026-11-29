import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'ads_impl.dart';
import 'api.dart';
import 'store.dart';
import 'ui.dart';

class EarnPage extends StatefulWidget {
  const EarnPage({super.key});

  @override
  State<EarnPage> createState() => _EarnPageState();
}

class _EarnPageState extends State<EarnPage> {
  bool _busy = false;

  void _snack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _open(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) {
      _snack('Некорректная ссылка');
      return;
    }
    try {
      final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!ok) _snack('Не удалось открыть страницу');
    } catch (_) {
      _snack('Не удалось открыть страницу');
    }
  }

  Future<void> _watchAd() async {
    setState(() => _busy = true);
    try {
      final session = await Api.adStart();
      final watched = await AdsService.showRewarded();
      if (!watched) {
        _snack('Реклама не досмотрена, награды нет');
        return;
      }
      final r = await Api.adClaim(session['token'].toString());
      _snack('Начислено ${rub(num2(r['reward']))}');
      await Store.i.refresh();
    } on ApiError catch (e) {
      _snack(e.message);
    } catch (_) {
      _snack('Не удалось показать рекламу');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _offerTile(Map<String, dynamic> o) {
    final isSurvey = o['kind'] == 'surveys';
    final desc = (o['description'] ?? '').toString();
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Panel(
        onTap: () => _open(o['url'].toString()),
        child: Row(
          children: [
            IconBadge(
              isSurvey ? Icons.poll_rounded : Icons.task_alt_rounded,
              isSurvey ? AppColors.green : AppColors.gold,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    o['name'].toString(),
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
                  ),
                  if (desc.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(desc, style: const TextStyle(color: AppColors.muted, fontSize: 13)),
                  ],
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: AppColors.muted),
          ],
        ),
      ),
    );
  }

  Widget _adCard(Map<String, dynamic> ads) {
    final left = (ads['left_today'] ?? 0) as num;
    final reward = num2(ads['reward']);
    final canWatch = !_busy && left > 0;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        color: AppColors.surface,
        border: Border.all(color: AppColors.gold.withAlpha(90)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const IconBadge(Icons.play_circle_rounded, AppColors.gold),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Смотри рекламу', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 17)),
                    const SizedBox(height: 2),
                    Text(
                      '${rub(reward, sign: true)} за ролик · осталось сегодня: $left',
                      style: const TextStyle(color: AppColors.muted, fontSize: 13),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: canWatch ? _watchAd : null,
            icon: _busy
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.play_arrow_rounded),
            label: Text(left > 0 ? 'Смотреть' : 'Лимит на сегодня исчерпан'),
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
        final earn = s.earn;
        final offers = <Map<String, dynamic>>[
          for (final o in (earn?['offerwalls'] as List<dynamic>? ?? []))
            Map<String, dynamic>.from(o as Map),
        ];
        final surveys = offers.where((o) => o['kind'] == 'surveys').toList();
        final tasks = offers.where((o) => o['kind'] != 'surveys').toList();
        final ads = earn?['ads'] == null ? null : Map<String, dynamic>.from(earn!['ads'] as Map);

        return RefreshIndicator(
          onRefresh: s.refresh,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            children: [
              const Text('Заработать', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              const Text(
                'Выбирай, как зарабатывать. Деньги придут на баланс автоматически.',
                style: TextStyle(color: AppColors.muted),
              ),
              const SizedBox(height: 18),
              if (s.error != null) ErrorBanner(s.error!),
              if (earn == null && s.loading)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 60),
                  child: Center(child: CircularProgressIndicator()),
                ),
              if (AdsService.available && ads != null) _adCard(ads),
              if (surveys.isNotEmpty) ...[
                const SectionTitle('Опросы'),
                for (final o in surveys) _offerTile(o),
              ],
              if (tasks.isNotEmpty) ...[
                const SectionTitle('Задания'),
                for (final o in tasks) _offerTile(o),
              ],
              if (earn != null && offers.isEmpty && !AdsService.available)
                const EmptyState(
                  icon: Icons.hourglass_empty_rounded,
                  text: 'Скоро здесь появятся задания.\nЗагляни чуть позже',
                ),
            ],
          ),
        );
      },
    );
  }
}
