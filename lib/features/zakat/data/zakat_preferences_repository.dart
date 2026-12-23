import 'package:shared_preferences/shared_preferences.dart';

import '../domain/zakat_entities.dart';

/// Persists the user's preferred currency, Nisab benchmark, and last manually
/// entered gold/silver prices locally in [SharedPreferences].
final class ZakatPreferencesRepository {
  ZakatPreferencesRepository(this._prefs);

  final SharedPreferences _prefs;

  static const String _currencyKey = 'zakat_currency_code';
  static const String _nisabKey = 'zakat_nisab_standard';
  static const String _goldPriceKey = 'zakat_gold_price_24';
  static const String _silverPriceKey = 'zakat_silver_price';

  ZakatSavedSettings load() {
    final goldPrice = _prefs.getDouble(_goldPriceKey) ?? 0;
    final silverPrice = _prefs.getDouble(_silverPriceKey) ?? 0;
    return ZakatSavedSettings(
      currency: ZakatCurrency.fromCode(_prefs.getString(_currencyKey)),
      nisabStandard: NisabStandard.fromName(_prefs.getString(_nisabKey)),
      goldPricePerGram24: goldPrice.isFinite && goldPrice >= 0 ? goldPrice : 0,
      silverPricePerGram: silverPrice.isFinite && silverPrice >= 0
          ? silverPrice
          : 0,
    );
  }

  Future<void> save(ZakatSavedSettings settings) async {
    await _prefs.setString(_currencyKey, settings.currency.code);
    await _prefs.setString(_nisabKey, settings.nisabStandard.name);
    await _prefs.setDouble(_goldPriceKey, settings.goldPricePerGram24);
    await _prefs.setDouble(_silverPriceKey, settings.silverPricePerGram);
  }
}
