import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../../quran/domain/quran_entities.dart';

/// Eye-comfort paper filters applied via `ColorFilter.matrix` on scanned pages.
enum MushafPaperFilter {
  original('الورق الأصلي', 'الألوان الطبيعية للطبعة'),
  sepia('الورق الدافئ', 'مريح للعين بصبغة ورقية دافئة'),
  night('الوضع الليلي الذكي', 'عكس مريح للإضاءة للقراءة الليلية');

  const MushafPaperFilter(this.labelAr, this.subtitleAr);

  final String labelAr;
  final String subtitleAr;

  static MushafPaperFilter fromKey(String? key) {
    return MushafPaperFilter.values.firstWhere(
      (f) => f.name == key,
      orElse: () => MushafPaperFilter.original,
    );
  }

  /// 4x5 RGBA matrix for `ColorFilter.matrix(...)`.
  /// Returns `null` for [original] so zero shader overhead is applied.
  List<double>? get colorMatrix => switch (this) {
    MushafPaperFilter.original => null,
    // Warm sepia paper transform keeping crisp dark ink.
    MushafPaperFilter.sepia => const <double>[
      0.94, 0.04, 0.00, 0.0, 4.0, // R
      0.02, 0.87, 0.02, 0.0, -2.0, // G
      0.00, 0.05, 0.72, 0.0, -10.0, // B
      0.00, 0.00, 0.00, 1.0, 0.0, // A
    ],
    // Soft smart invert: bright paper turns deep calm slate (#181C1B)
    // and dark ink turns soft warm ivory (#EBE6DC) without harsh contrast.
    MushafPaperFilter.night => const <double>[
      -0.84, 0.00, 0.00, 0.0, 232.0, // R
      0.00, -0.84, 0.00, 0.0, 229.0, // G
      0.00, 0.00, -0.80, 0.0, 218.0, // B
      0.00, 0.00, 0.00, 1.0, 0.0, // A
    ],
  };
}

/// Page spread layout mode for the scanned Mushaf reader.
enum MushafSpreadMode {
  auto('تلقائي', 'صفحتان بالعرض أو الأجهزة اللوحية'),
  single('صفحة واحدة', 'عرض صفحة مفردة'),
  doublePage('صفحتان متقابلتان', 'محاكاة المصحف الورقي المفتوح');

  const MushafSpreadMode(this.labelAr, this.subtitleAr);

  final String labelAr;
  final String subtitleAr;

  static MushafSpreadMode fromKey(String? key) {
    return MushafSpreadMode.values.firstWhere(
      (m) => m.name == key,
      orElse: () => MushafSpreadMode.auto,
    );
  }
}

/// Offline download state for a scanned Mushaf edition.
enum MushafEditionDownloadStatus {
  notDownloaded('غير محمّل'),
  partial('محمّل جزئياً'),
  complete('محمّل بالكامل');

  const MushafEditionDownloadStatus(this.labelAr);
  final String labelAr;
}

/// Riwayah grouping for scanned Mushaf editions (extends beyond text DBs).
enum MushafEditionRiwayahGroup {
  hafs('حفص عن عاصم'),
  warsh('ورش عن نافع'),
  qalun('قالون عن نافع'),
  duri('الدوري عن أبي عمرو'),
  shubah('شعبة عن عاصم'),
  susi('السوسي عن أبي عمرو');

  const MushafEditionRiwayahGroup(this.labelAr);
  final String labelAr;
}

/// Filter chips shown in [MushafEditionsScreen].
enum MushafEditionFilter {
  all('الكل'),
  hafs('حفص'),
  warsh('ورش'),
  qalun('قالون'),
  duri('الدوري'),
  tajweed('التجويد'),
  indopak('الخط الهندي'),
  other('شعبة والسوسي');

  const MushafEditionFilter(this.labelAr);
  final String labelAr;
}

/// Metadata descriptor for one scanned Mushaf edition.
///
/// Never assumes `604` pages — every edition carries its own [totalPages]
/// (e.g. `604` for Madani or `610` for IndoPak 15-line), URL pattern, and
/// optional ayah coordinate CSV metadata.
@immutable
final class MushafEdition {
  const MushafEdition({
    required this.id,
    required this.nameAr,
    required this.subtitleAr,
    required this.sourceLabelAr,
    required this.riwayah,
    required this.totalPages,
    required this.baseUrl,
    required this.filePrefix,
    required this.pagePadding,
    required this.extension,
    required this.referenceWidth,
    required this.referenceHeight,
    required this.approxSizeMb,
    this.riwayahGroup = MushafEditionRiwayahGroup.hafs,
    this.thumbnailPage = 1,
    this.coordsCsvUrl,
    this.supportsTajweedColors = false,
    this.isIndoPak = false,
  });

  final String id;
  final String nameAr;
  final String subtitleAr;
  final String sourceLabelAr;
  final QuranRiwayah riwayah;
  final MushafEditionRiwayahGroup riwayahGroup;
  final int totalPages;
  final String baseUrl;
  final String filePrefix;
  final int pagePadding;
  final String extension;
  final double referenceWidth;
  final double referenceHeight;
  final int approxSizeMb;
  final int thumbnailPage;
  final String? coordsCsvUrl;
  final bool supportsTajweedColors;
  final bool isIndoPak;

  bool get hasAyahCoordinates =>
      coordsCsvUrl != null && coordsCsvUrl!.isNotEmpty;

  double get aspectRatio => referenceWidth / referenceHeight;

  int clampPage(int page) => page.clamp(1, totalPages);

  bool matchesFilter(MushafEditionFilter filter) {
    return switch (filter) {
      MushafEditionFilter.all => true,
      MushafEditionFilter.hafs =>
        riwayahGroup == MushafEditionRiwayahGroup.hafs,
      MushafEditionFilter.warsh =>
        riwayahGroup == MushafEditionRiwayahGroup.warsh,
      MushafEditionFilter.qalun =>
        riwayahGroup == MushafEditionRiwayahGroup.qalun,
      MushafEditionFilter.duri =>
        riwayahGroup == MushafEditionRiwayahGroup.duri,
      MushafEditionFilter.tajweed => supportsTajweedColors,
      MushafEditionFilter.indopak => isIndoPak,
      MushafEditionFilter.other =>
        riwayahGroup == MushafEditionRiwayahGroup.shubah ||
            riwayahGroup == MushafEditionRiwayahGroup.susi,
    };
  }

  /// Maps a page from this edition safely to the 604-page reference index used
  /// by offline surah/juz/khatmah tables so non-604 editions never go out of bounds.
  int toReference604Page(int page) => MushafPageSyncHelper.mapPage(
    page: page,
    fromTotalPages: totalPages,
    toTotalPages: 604,
  );

  String fileNameForPage(int page) {
    final safe = clampPage(page);
    final numStr = pagePadding > 0
        ? safe.toString().padLeft(pagePadding, '0')
        : safe.toString();
    return '$filePrefix$numStr.$extension';
  }

  String pageUrl(int page) => '$baseUrl${fileNameForPage(page)}';

  String get thumbnailUrl => pageUrl(thumbnailPage);
}

/// Flexible registry of 15 live HTTP-200 verified scanned Mushaf editions across
/// Hafs, Warsh, Qalun, Shu'bah, Al-Duri, Al-Susi, Tajweed V4, and IndoPak 15-line.
///
/// Zero page images are bundled inside app assets so `arm64-v8a` APK stays
/// compact. Every edition below passed strict `HTTP 200` + `image/*` + `>2KB`
/// checks on page 1, middle page, and last page.
abstract final class MushafEditionRegistry {
  static const List<MushafEdition> catalog = <MushafEdition>[
    // ─── Hafs 'an Asim (5) ────────────────────────────────────────────────
    MushafEdition(
      id: 'madinah_classic_hafs',
      nameAr: 'مصحف المدينة الكلاسيكي (١٤٠٥هـ)',
      subtitleAr: '١٥ سطراً • طبعة عالية الوضوح وخفيفة الحجم',
      sourceLabelAr: 'مجمع الملك فهد / Quran.com',
      riwayah: QuranRiwayah.hafs,
      totalPages: 604,
      baseUrl: 'https://android.quran.com/data/width_1024/',
      filePrefix: 'page',
      pagePadding: 3,
      extension: 'png',
      referenceWidth: 1024,
      referenceHeight: 1656,
      approxSizeMb: 42,
    ),
    MushafEdition(
      id: 'tajweed_hafs',
      nameAr: 'مصحف التجويد الملوّن (دار المعرفة — حفص)',
      subtitleAr: 'أحكام التجويد ملوّنة داخل الصفحات',
      sourceLabelAr: 'مشروع آيات / QuranHub CDN',
      riwayah: QuranRiwayah.hafs,
      totalPages: 604,
      baseUrl: 'https://cdn.jsdelivr.net/gh/QuranHub/quran-pages-images@main/ayat/tajweed/',
      filePrefix: '',
      pagePadding: 0,
      extension: 'png',
      referenceWidth: 456,
      referenceHeight: 707,
      approxSizeMb: 72,
      supportsTajweedColors: true,
    ),
    MushafEdition(
      id: 'tajweed_v4_light',
      nameAr: 'مصحف التجويد الملوّن (مجمع الملك فهد V4)',
      subtitleAr: 'دقة فائقة بخط مجمع الملك فهد مع ألوان التجويد',
      sourceLabelAr: 'SakinaDevGroup / jsDelivr CDN',
      riwayah: QuranRiwayah.hafs,
      totalPages: 604,
      baseUrl: 'https://cdn.jsdelivr.net/gh/SakinaDevGroup/mushaf-tajweed-cdn@main/light/',
      filePrefix: 'p',
      pagePadding: 0,
      extension: 'png',
      referenceWidth: 1080,
      referenceHeight: 2160,
      approxSizeMb: 98,
      supportsTajweedColors: true,
    ),
    MushafEdition(
      id: 'kfgqpc_hafs_wasat',
      nameAr: 'مصحف المدينة الحديث (مجمع الملك فهد)',
      subtitleAr: 'طبعة وسط حديثة • يدعم تظليل الآيات باللمس',
      sourceLabelAr: 'مجمع الملك فهد / QuranHub CDN',
      riwayah: QuranRiwayah.hafs,
      totalPages: 604,
      baseUrl: 'https://cdn.jsdelivr.net/gh/QuranHub/quran-pages-images@main/kfgqpc/hafs-wasat/',
      filePrefix: '',
      pagePadding: 0,
      extension: 'jpg',
      referenceWidth: 807,
      referenceHeight: 1205,
      approxSizeMb: 185,
      coordsCsvUrl: 'https://cdn.jsdelivr.net/gh/QuranHub/quran-pages-images@main/kfgqpc/hafs-wasat/data/data.csv',
    ),
    MushafEdition(
      id: 'motakafi_hafs',
      nameAr: 'مصحف المدينة WebP (حفص — معتكفي)',
      subtitleAr: 'صور WebP سريعة ومضبوطة لطبعة مجمع الملك فهد',
      sourceLabelAr: 'Motakafi / Cloudflare Pages',
      riwayah: QuranRiwayah.hafs,
      totalPages: 604,
      baseUrl: 'https://motakafi-mushaf.pages.dev/images/hafs/',
      filePrefix: '',
      pagePadding: 3,
      extension: 'webp',
      referenceWidth: 654,
      referenceHeight: 960,
      approxSizeMb: 102,
    ),

    // ─── IndoPak 15-Line Naskh (1) ───────────────────────────────────────
    MushafEdition(
      id: 'indopak_15_line',
      nameAr: 'المصحف الهندي / النستعليق (١٥ سطراً — ٦١٠ صفحة)',
      subtitleAr: 'طبعة ١٥ سطراً القياسية بالرسم الهندي الواضح',
      sourceLabelAr: 'IndoPak 15-Line / jsDelivr CDN',
      riwayah: QuranRiwayah.hafs,
      totalPages: 610,
      baseUrl: 'https://cdn.jsdelivr.net/gh/1uc1d23/IndoPak-15-Line-Naskh-Mushaf-Page-Images@main/standardized_pages/',
      filePrefix: '',
      pagePadding: 0,
      extension: 'png',
      referenceWidth: 1607,
      referenceHeight: 2411,
      approxSizeMb: 180,
      isIndoPak: true,
    ),

    // ─── Warsh 'an Nafi' (4) ─────────────────────────────────────────────
    MushafEdition(
      id: 'kfgqpc_warsh',
      nameAr: 'مصحف المدينة (ورش — مجمع الملك فهد)',
      subtitleAr: 'الطبعة الرسمية برواية ورش عن نافع',
      sourceLabelAr: 'مجمع الملك فهد / QuranHub CDN',
      riwayah: QuranRiwayah.warsh,
      riwayahGroup: MushafEditionRiwayahGroup.warsh,
      totalPages: 604,
      baseUrl: 'https://cdn.jsdelivr.net/gh/QuranHub/quran-pages-images@main/kfgqpc/warsh/',
      filePrefix: '',
      pagePadding: 0,
      extension: 'jpg',
      referenceWidth: 912,
      referenceHeight: 1345,
      approxSizeMb: 215,
    ),
    MushafEdition(
      id: 'madinah_warsh_fast',
      nameAr: 'مصحف المدينة (ورش — نسخة خفيفة)',
      subtitleAr: 'تحميل أسرع وحجم أقل للقراءة اليومية',
      sourceLabelAr: 'Quran.com (Warsh)',
      riwayah: QuranRiwayah.warsh,
      riwayahGroup: MushafEditionRiwayahGroup.warsh,
      totalPages: 604,
      baseUrl: 'https://android.quran.com/data/warsh/width_1024/',
      filePrefix: 'page',
      pagePadding: 3,
      extension: 'png',
      referenceWidth: 1024,
      referenceHeight: 1600,
      approxSizeMb: 95,
    ),
    MushafEdition(
      id: 'ayat_warsh',
      nameAr: 'مصحف ورش (طبعة آيات المغاربي)',
      subtitleAr: 'ضبط ورش • يدعم تظليل الآيات باللمس',
      sourceLabelAr: 'مشروع آيات / QuranHub CDN',
      riwayah: QuranRiwayah.warsh,
      riwayahGroup: MushafEditionRiwayahGroup.warsh,
      totalPages: 604,
      baseUrl: 'https://cdn.jsdelivr.net/gh/QuranHub/quran-pages-images@main/ayat/warsh/',
      filePrefix: '',
      pagePadding: 0,
      extension: 'png',
      referenceWidth: 620,
      referenceHeight: 1005,
      approxSizeMb: 70,
      coordsCsvUrl: 'https://cdn.jsdelivr.net/gh/QuranHub/quran-pages-images@main/ayat/warsh/data/data.csv',
    ),
    MushafEdition(
      id: 'motakafi_warsh',
      nameAr: 'مصحف المدينة WebP (ورش — معتكفي)',
      subtitleAr: 'طبعة مجمع الملك فهد برواية ورش بصيغة WebP خفيفة',
      sourceLabelAr: 'Motakafi / Cloudflare Pages',
      riwayah: QuranRiwayah.warsh,
      riwayahGroup: MushafEditionRiwayahGroup.warsh,
      totalPages: 604,
      baseUrl: 'https://motakafi-mushaf.pages.dev/images/warsh/',
      filePrefix: '',
      pagePadding: 3,
      extension: 'webp',
      referenceWidth: 654,
      referenceHeight: 960,
      approxSizeMb: 75,
    ),

    // ─── Qalun 'an Nafi' (2) ─────────────────────────────────────────────
    MushafEdition(
      id: 'madinah_qalun_hd',
      nameAr: 'مصحف المدينة برواية قالون عن نافع (HD)',
      subtitleAr: 'طبعة مجمع الملك فهد عالية الدقة برواية قالون',
      sourceLabelAr: 'Quran.com (Qaloon)',
      riwayah: QuranRiwayah.hafs,
      riwayahGroup: MushafEditionRiwayahGroup.qalun,
      totalPages: 604,
      baseUrl: 'https://android.quran.com/data/qaloon/width_1024/',
      filePrefix: 'page',
      pagePadding: 3,
      extension: 'png',
      referenceWidth: 1024,
      referenceHeight: 1600,
      approxSizeMb: 88,
    ),
    MushafEdition(
      id: 'motakafi_qalun',
      nameAr: 'مصحف المدينة WebP (قالون عن نافع)',
      subtitleAr: 'طبعة مجمع الملك فهد برواية قالون بصيغة WebP',
      sourceLabelAr: 'Motakafi / Cloudflare Pages',
      riwayah: QuranRiwayah.hafs,
      riwayahGroup: MushafEditionRiwayahGroup.qalun,
      totalPages: 604,
      baseUrl: 'https://motakafi-mushaf.pages.dev/images/qalun/',
      filePrefix: '',
      pagePadding: 3,
      extension: 'webp',
      referenceWidth: 654,
      referenceHeight: 960,
      approxSizeMb: 82,
    ),

    // ─── Shu'bah, Al-Duri, Al-Susi (3) ───────────────────────────────────
    MushafEdition(
      id: 'motakafi_shubah',
      nameAr: 'مصحف المدينة برواية شعبة عن عاصم',
      subtitleAr: 'طبعة مجمع الملك فهد الرسمية بصيغة WebP',
      sourceLabelAr: 'Motakafi / Cloudflare Pages',
      riwayah: QuranRiwayah.hafs,
      riwayahGroup: MushafEditionRiwayahGroup.shubah,
      totalPages: 604,
      baseUrl: 'https://motakafi-mushaf.pages.dev/images/shubah/',
      filePrefix: '',
      pagePadding: 3,
      extension: 'webp',
      referenceWidth: 654,
      referenceHeight: 960,
      approxSizeMb: 74,
    ),
    MushafEdition(
      id: 'motakafi_duri',
      nameAr: 'مصحف المدينة برواية الدوري عن أبي عمرو',
      subtitleAr: 'طبعة مجمع الملك فهد الرسمية بصيغة WebP',
      sourceLabelAr: 'Motakafi / Cloudflare Pages',
      riwayah: QuranRiwayah.hafs,
      riwayahGroup: MushafEditionRiwayahGroup.duri,
      totalPages: 604,
      baseUrl: 'https://motakafi-mushaf.pages.dev/images/duri/',
      filePrefix: '',
      pagePadding: 3,
      extension: 'webp',
      referenceWidth: 654,
      referenceHeight: 960,
      approxSizeMb: 73,
    ),
    MushafEdition(
      id: 'motakafi_susi',
      nameAr: 'مصحف المدينة برواية السوسي عن أبي عمرو',
      subtitleAr: 'طبعة مجمع الملك فهد الرسمية بصيغة WebP',
      sourceLabelAr: 'Motakafi / Cloudflare Pages',
      riwayah: QuranRiwayah.hafs,
      riwayahGroup: MushafEditionRiwayahGroup.susi,
      totalPages: 604,
      baseUrl: 'https://motakafi-mushaf.pages.dev/images/susi/',
      filePrefix: '',
      pagePadding: 3,
      extension: 'webp',
      referenceWidth: 654,
      referenceHeight: 960,
      approxSizeMb: 70,
    ),
  ];

  static List<MushafEdition> forRiwayah(QuranRiwayah riwayah) =>
      catalog.where((e) => e.riwayah == riwayah).toList(growable: false);

  static List<MushafEdition> forFilter(MushafEditionFilter filter) =>
      catalog.where((e) => e.matchesFilter(filter)).toList(growable: false);

  static MushafEdition defaultForRiwayah(QuranRiwayah riwayah) =>
      riwayah == QuranRiwayah.warsh
      ? byId('madinah_warsh_fast')
      : byId('madinah_classic_hafs');

  static MushafEdition byId(String id) {
    for (final edition in catalog) {
      if (edition.id == id) {
        return edition;
      }
    }
    return catalog.first;
  }
}

/// Ayah anchor coordinate on a scanned Mushaf page (`data.csv`: `aya_id,page,x,y`).
@immutable
final class AyahPageCoord {
  const AyahPageCoord({
    required this.ayaId,
    required this.page,
    required this.nx,
    required this.ny,
  });

  /// Global Kufi ayah index (`1..6236`).
  final int ayaId;
  final int page;

  /// Normalized X coordinate (`0.0..1.0`).
  final double nx;

  /// Normalized Y coordinate (`0.0..1.0`).
  final double ny;

  /// Parses `aya_id,page,x,y` CSV lines safely into a page-indexed map.
  static Map<int, List<AyahPageCoord>> parseCsv(
    String csv, {
    required double referenceWidth,
    required double referenceHeight,
  }) {
    final safeW = referenceWidth <= 0 ? 1.0 : referenceWidth;
    final safeH = referenceHeight <= 0 ? 1.0 : referenceHeight;
    final grouped = <int, List<AyahPageCoord>>{};

    for (final rawLine in csv.split('\n')) {
      final line = rawLine.trim();
      if (line.isEmpty || line.startsWith('aya_id')) {
        continue;
      }
      final parts = line.split(',');
      if (parts.length < 4) {
        continue;
      }
      final ayaId = int.tryParse(parts[0].trim());
      final page = int.tryParse(parts[1].trim());
      final x = double.tryParse(parts[2].trim());
      final y = double.tryParse(parts[3].trim());
      if (ayaId == null || page == null || x == null || y == null) {
        continue;
      }
      final entry = AyahPageCoord(
        ayaId: ayaId,
        page: page,
        nx: (x / safeW).clamp(0.0, 1.0),
        ny: (y / safeH).clamp(0.0, 1.0),
      );
      (grouped[page] ??= <AyahPageCoord>[]).add(entry);
    }

    return grouped;
  }

  /// Finds the nearest ayah anchor to a normalized tap point `(tapNx, tapNy)`.
  static AyahPageCoord? findNearest({
    required List<AyahPageCoord> coords,
    required double tapNx,
    required double tapNy,
    double maxDistance = 0.22,
  }) {
    AyahPageCoord? best;
    var bestDistSq = maxDistance * maxDistance;
    for (final c in coords) {
      final dx = c.nx - tapNx;
      final dy = c.ny - tapNy;
      final distSq = dx * dx + dy * dy;
      if (distSq <= bestDistSq) {
        bestDistSq = distSq;
        best = c;
      }
    }
    return best;
  }
}

/// Disk cache usage snapshot for a single [MushafEdition].
@immutable
final class MushafEditionStats {
  const MushafEditionStats({
    required this.editionId,
    required this.downloadedPages,
    required this.totalPages,
    required this.bytesUsed,
  });

  final String editionId;
  final int downloadedPages;
  final int totalPages;
  final int bytesUsed;

  MushafEditionDownloadStatus get status {
    if (downloadedPages <= 0) {
      return MushafEditionDownloadStatus.notDownloaded;
    }
    if (downloadedPages >= totalPages) {
      return MushafEditionDownloadStatus.complete;
    }
    return MushafEditionDownloadStatus.partial;
  }

  double get progress =>
      totalPages <= 0 ? 0.0 : (downloadedPages / totalPages).clamp(0.0, 1.0);

  String get formattedSize {
    if (bytesUsed <= 0) {
      return '0 م.ب';
    }
    final mb = bytesUsed / (1024 * 1024);
    if (mb >= 1.0) {
      return '${mb.toStringAsFixed(1)} م.ب';
    }
    final kb = math.max(1, (bytesUsed / 1024).round());
    return '$kb ك.ب';
  }
}

/// Persisted user settings for the scanned Mushaf reader (auto Backup/Restore).
@immutable
final class MushafScannedPreferences {
  const MushafScannedPreferences({
    this.selectedEditionId = 'madinah_classic_hafs',
    this.paperFilter = MushafPaperFilter.original,
    this.spreadMode = MushafSpreadMode.auto,
    this.brightness = 1.0,
    this.showAyahMarkers = true,
  });

  factory MushafScannedPreferences.fromJson(Map<String, dynamic> json) {
    final rawBrightness = (json['brightness'] as num?)?.toDouble() ?? 1.0;
    return MushafScannedPreferences(
      selectedEditionId:
          (json['selectedEditionId'] as String?)?.trim().isNotEmpty == true
          ? (json['selectedEditionId'] as String).trim()
          : 'madinah_classic_hafs',
      paperFilter: MushafPaperFilter.fromKey(json['paperFilter'] as String?),
      spreadMode: MushafSpreadMode.fromKey(json['spreadMode'] as String?),
      brightness: rawBrightness.clamp(0.35, 1.0),
      showAyahMarkers: json['showAyahMarkers'] != false,
    );
  }

  static const String storageKey = 'mushaf_scanned_prefs_v1';

  final String selectedEditionId;
  final MushafPaperFilter paperFilter;
  final MushafSpreadMode spreadMode;
  final double brightness;
  final bool showAyahMarkers;

  MushafEdition get selectedEdition =>
      MushafEditionRegistry.byId(selectedEditionId);

  MushafScannedPreferences copyWith({
    String? selectedEditionId,
    MushafPaperFilter? paperFilter,
    MushafSpreadMode? spreadMode,
    double? brightness,
    bool? showAyahMarkers,
  }) {
    return MushafScannedPreferences(
      selectedEditionId: selectedEditionId ?? this.selectedEditionId,
      paperFilter: paperFilter ?? this.paperFilter,
      spreadMode: spreadMode ?? this.spreadMode,
      brightness: brightness ?? this.brightness,
      showAyahMarkers: showAyahMarkers ?? this.showAyahMarkers,
    );
  }

  Map<String, Object> toJson() => <String, Object>{
    'selectedEditionId': selectedEditionId,
    'paperFilter': paperFilter.name,
    'spreadMode': spreadMode.name,
    'brightness': brightness,
    'showAyahMarkers': showAyahMarkers,
  };

  String toJsonString() => jsonEncode(toJson());
}

/// Pure helpers for cross-edition page mapping and hizb-quarter labels.
abstract final class MushafPageSyncHelper {
  /// Maps a page number cleanly between editions that may have different total
  /// page counts (e.g. `604` <-> `559` <-> `522`).
  static int mapPage({
    required int page,
    required int fromTotalPages,
    required int toTotalPages,
  }) {
    if (fromTotalPages <= 1 || toTotalPages <= 1) {
      return 1;
    }
    if (fromTotalPages == toTotalPages) {
      return page.clamp(1, toTotalPages);
    }
    final safePage = page.clamp(1, fromTotalPages);
    final ratio = (safePage - 1) / (fromTotalPages - 1);
    return (ratio * (toTotalPages - 1)).round().clamp(0, toTotalPages - 1) + 1;
  }

  /// Returns an Arabic label for a `hizbQuarter` (`1..240`).
  static String quarterLabelAr(int hizbQuarter) {
    final safe = hizbQuarter.clamp(1, 240);
    final rem = (safe - 1) % 4;
    return switch (rem) {
      0 => 'بداية الحزب',
      1 => 'ربع الحزب',
      2 => 'نصف الحزب',
      _ => 'ثلاثة أرباع الحزب',
    };
  }

  /// Returns the spread page pair `(rightPage, leftPage)` in true RTL Arabic
  /// book order (`leftPage` may be `null` on cover page 1 or final odd page).
  static (int rightPage, int? leftPage) rtlSpreadFor(
    int page, {
    required int totalPages,
  }) {
    final safe = page.clamp(1, totalPages);
    if (safe == 1) {
      return (1, totalPages >= 2 ? 2 : null);
    }
    final start = safe.isEven ? safe : safe - 1;
    final right = start.clamp(1, totalPages);
    final left = (right + 1 <= totalPages) ? right + 1 : null;
    return (right, left);
  }
}
