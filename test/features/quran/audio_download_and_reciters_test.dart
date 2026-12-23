import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:path/path.dart' as p;
import 'package:wird/core/network/dio_client.dart';
import 'package:wird/core/storage/user_preferences.dart';
import 'package:wird/features/quran/data/audio_download_manager.dart';
import 'package:wird/features/quran/domain/audio_entities.dart';
import 'package:wird/features/quran/domain/quran_entities.dart';

class _MockDioClient extends Mock implements DioClient {}

class _MockDio extends Mock implements Dio {}

void main() {
  late Directory tempDir;
  late _MockDioClient mockDioClient;
  late _MockDio mockDio;
  late AudioDownloadManager manager;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('wird_audio_test_');
    mockDioClient = _MockDioClient();
    mockDio = _MockDio();
    when(() => mockDioClient.raw).thenReturn(mockDio);
    manager = AudioDownloadManager(
      dioClient: mockDioClient,
      baseDirectoryProvider: () async => tempDir,
    );
  });

  tearDown(() async {
    if (tempDir.existsSync()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('Hafs reciters support ayah-by-ayah and Warsh reciters use full-surah mode safely', () {
    final hafs = QuranReciter.forRiwayah(AudioRiwayahPreference.hafs);
    final warsh = QuranReciter.forRiwayah(AudioRiwayahPreference.warsh);

    expect(hafs.length, greaterThanOrEqualTo(4));
    expect(warsh.length, greaterThanOrEqualTo(3));

    final ayahByAyahHafs = hafs.where((r) => r.supportsAyahByAyah).toList();
    expect(ayahByAyahHafs.length, greaterThanOrEqualTo(4));
    for (final reciter in ayahByAyahHafs) {
      expect(reciter.ayahUrl(1, 1), endsWith('/001001.mp3'));
      expect(reciter.ayahUrl(114, 6), endsWith('/114006.mp3'));
    }
    for (final reciter in hafs) {
      expect(reciter.surahUrl(2), endsWith('/002.mp3'));
    }

    for (final reciter in warsh) {
      expect(reciter.supportsAyahByAyah, isFalse);
      expect(reciter.ayahUrl(1, 1), isNull);
      expect(reciter.surahUrl(1), endsWith('/001.mp3'));
      expect(
        reciter.surahUrl(QuranConstants.totalSurahs),
        endsWith('/114.mp3'),
      );
    }
  });

  test('downloadSurah refuses gracefully when offline', () async {
    when(() => mockDioClient.hasNetworkConnection())
        .thenAnswer((_) async => false);

    final res = await manager.downloadSurah(
      reciter: QuranReciter.byId('yassen_warsh'),
      surahId: 1,
      onProgress: (_) {},
    );
    expect(res.isFailure, isTrue);
    expect(res.failureOrNull?.code, 'network_no_connection');
  });

  test(
    'atomic download writes .part then renames to .mp3 and cleans up failures',
    () async {
      when(() => mockDioClient.hasNetworkConnection())
          .thenAnswer((_) async => true);

      final reciter = QuranReciter.byId('yassen_warsh');

      // Simulate successful download writing bytes to temp .part file.
      when(
        () => mockDio.download(
          any(),
          any<String>(),
          cancelToken: any(named: 'cancelToken'),
          deleteOnError: any(named: 'deleteOnError'),
          onReceiveProgress: any(named: 'onReceiveProgress'),
        ),
      ).thenAnswer((invocation) async {
        final savePath = invocation.positionalArguments[1] as String;
        expect(savePath, endsWith('.mp3.part'));
        await File(savePath).writeAsBytes(List<int>.filled(2048, 7));
        return Response<dynamic>(
          requestOptions: RequestOptions(path: savePath),
          statusCode: 200,
        );
      });

      final ok = await manager.downloadSurah(
        reciter: reciter,
        surahId: 1,
        onProgress: (_) {},
      );
      expect(ok.isSuccess, isTrue);
      expect(ok.valueOrNull!.path, endsWith('001.mp3'));
      expect(File('${ok.valueOrNull!.path}.part').existsSync(), isFalse);

      final listed = (await manager.listDownloads()).valueOrNull!;
      expect(listed, hasLength(1));
      expect(listed.first.bytes, 2048);

      // Stray .part file gets purged automatically during listing.
      final strayPart = File(
        p.join(tempDir.path, 'wird_audio', reciter.id, '002.mp3.part'),
      );
      await strayPart.writeAsBytes([1, 2, 3]);
      final listedAgain = (await manager.listDownloads()).valueOrNull!;
      expect(listedAgain, hasLength(1));
      expect(strayPart.existsSync(), isFalse);

      // Failed download deletes partial file and leaves no corrupt .mp3.
      when(
        () => mockDio.download(
          any(),
          any<String>(),
          cancelToken: any(named: 'cancelToken'),
          deleteOnError: any(named: 'deleteOnError'),
          onReceiveProgress: any(named: 'onReceiveProgress'),
        ),
      ).thenAnswer((invocation) async {
        final savePath = invocation.positionalArguments[1] as String;
        await File(savePath).writeAsBytes([9, 9]);
        throw DioException(
          requestOptions: RequestOptions(path: savePath),
          type: DioExceptionType.connectionError,
        );
      });

      final failed = await manager.downloadSurah(
        reciter: reciter,
        surahId: 3,
        onProgress: (_) {},
      );
      expect(failed.isFailure, isTrue);
      expect(await manager.getLocalSurahFile(reciter.id, 3), isNull);

      // Delete single surah and verify removal.
      await manager.deleteSurah(reciter.id, 1);
      expect(await manager.getLocalSurahFile(reciter.id, 1), isNull);
    },
  );
}
