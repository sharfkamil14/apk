/// Заглушка рекламы. Если при сборке задана переменная YANDEX_AD_UNIT_ID,
/// скрипт tool/prepare_android.sh подменяет этот файл на tool/ads_yandex.dart.txt.
class AdsService {
  static bool get available => false;

  static Future<void> init() async {}

  /// true, если пользователь досмотрел рекламу до награды
  static Future<bool> showRewarded() async => false;
}
