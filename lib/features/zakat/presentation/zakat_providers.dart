import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/core_providers.dart';
import '../data/zakat_preferences_repository.dart';
import '../domain/zakat_entities.dart';

final zakatPreferencesRepositoryProvider = Provider<ZakatPreferencesRepository>(
  (ref) => ZakatPreferencesRepository(ref.watch(sharedPreferencesProvider)),
);

final class ZakatSettingsNotifier extends Notifier<ZakatSavedSettings> {
  @override
  ZakatSavedSettings build() {
    return ref.watch(zakatPreferencesRepositoryProvider).load();
  }

  Future<void> _update(ZakatSavedSettings next) async {
    state = next;
    await ref.read(zakatPreferencesRepositoryProvider).save(next);
  }

  Future<void> setCurrency(ZakatCurrency currency) =>
      _update(state.copyWith(currency: currency));

  Future<void> setNisabStandard(NisabStandard standard) =>
      _update(state.copyWith(nisabStandard: standard));

  Future<void> setGoldPrice(double price) => _update(
    state.copyWith(
      goldPricePerGram24: price.isFinite && price >= 0 ? price : 0,
    ),
  );

  Future<void> setSilverPrice(double price) => _update(
    state.copyWith(
      silverPricePerGram: price.isFinite && price >= 0 ? price : 0,
    ),
  );
}

final zakatSettingsProvider =
    NotifierProvider<ZakatSettingsNotifier, ZakatSavedSettings>(
      ZakatSettingsNotifier.new,
    );
