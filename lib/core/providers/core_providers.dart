import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../database/app_database.dart';
import '../errors/failures.dart';
import '../network/dio_client.dart';
import '../storage/preferences_repository.dart';
import '../storage/user_preferences.dart';

/// Overridden in `main()` after asynchronous initialization.
final sharedPreferencesProvider = Provider<SharedPreferences>((ref) {
  throw UnimplementedError(
    'sharedPreferencesProvider must be overridden inside ProviderScope at startup.',
  );
});

final preferencesRepositoryProvider = Provider<PreferencesRepository>((ref) {
  return SharedPreferencesRepository(ref.watch(sharedPreferencesProvider));
});

final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});

final connectivityProvider = Provider<Connectivity>((ref) {
  return Connectivity();
});

final dioClientProvider = Provider<DioClient>((ref) {
  return DioClient(connectivity: ref.watch(connectivityProvider));
});

/// Emits live network connectivity status without crashing if unavailable.
final isOnlineProvider = StreamProvider<bool>((ref) async* {
  final connectivity = ref.watch(connectivityProvider);
  final initial = await connectivity.checkConnectivity();
  yield initial.any((item) => item != ConnectivityResult.none);
  await for (final changes in connectivity.onConnectivityChanged) {
    yield changes.any((item) => item != ConnectivityResult.none);
  }
});

/// Holds persisted [UserPreferences] and exposes explicit update helpers.
///
/// If persisting fails, the previous state is preserved and the [Failure] is
/// returned so the UI can display an accurate Arabic error message.
final class UserPreferencesNotifier extends Notifier<UserPreferences> {
  @override
  UserPreferences build() {
    return ref.watch(preferencesRepositoryProvider).load();
  }

  Future<Failure?> _commit(UserPreferences next) async {
    final repo = ref.read(preferencesRepositoryProvider);
    final result = await repo.save(next);
    if (!ref.mounted) {
      return result.failureOrNull;
    }
    return result.when(
      success: (saved) {
        state = saved;
        return null;
      },
      failure: (failure) => failure,
    );
  }

  Future<Failure?> setThemeMode(ThemeModePreference mode) {
    return _commit(state.copyWith(themeMode: mode));
  }

  Future<Failure?> setThemePalette(WirdThemePalette palette) {
    return _commit(state.copyWith(themePalette: palette));
  }

  Future<Failure?> setUiFontScale(double scale) {
    return _commit(state.copyWith(uiFontScale: scale));
  }

  Future<Failure?> setQuranFontScale(double scale) {
    return _commit(state.copyWith(quranFontScale: scale));
  }

  Future<Failure?> setCalculationMethod(CalculationMethodId method) {
    return _commit(state.copyWith(calculationMethod: method));
  }

  Future<Failure?> setMadhab(MadhabPreference madhab) {
    return _commit(state.copyWith(madhab: madhab));
  }

  Future<Failure?> setAudioRiwayah(AudioRiwayahPreference riwayah) {
    return _commit(state.copyWith(audioRiwayah: riwayah));
  }

  Future<Failure?> setHijriOffsetDays(int offsetDays) {
    return _commit(state.copyWith(hijriOffsetDays: offsetDays));
  }

  Future<Failure?> setUseArabicDigits({required bool enabled}) {
    return _commit(state.copyWith(useArabicDigits: enabled));
  }

  Future<Failure?> setUseDynamicColor({required bool enabled}) {
    return _commit(state.copyWith(useDynamicColor: enabled));
  }

  Future<Failure?> setHapticsEnabled({required bool enabled}) {
    return _commit(state.copyWith(hapticsEnabled: enabled));
  }

  Future<Failure?> saveLastQuranPosition({
    required int page,
    required int surah,
    required int ayah,
  }) {
    return _commit(
      state.copyWith(
        lastQuranPage: page,
        lastQuranSurah: surah,
        lastQuranAyah: ayah,
      ),
    );
  }

  Future<Failure?> resetAll() async {
    final repo = ref.read(preferencesRepositoryProvider);
    final result = await repo.reset();
    return result.when(
      success: (defaults) {
        state = defaults;
        return null;
      },
      failure: (failure) => failure,
    );
  }
}

final userPreferencesProvider =
    NotifierProvider<UserPreferencesNotifier, UserPreferences>(
      UserPreferencesNotifier.new,
    );
