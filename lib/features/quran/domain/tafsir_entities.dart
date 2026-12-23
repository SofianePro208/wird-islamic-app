import 'package:flutter/foundation.dart';

/// Metadata descriptor for an Arabic tafsir edition supported by Wird.
@immutable
final class TafsirEdition {
  const TafsirEdition({
    required this.slug,
    required this.nameAr,
    required this.authorAr,
    required this.descriptionAr,
    required this.isBundledOffline,
    this.remoteSlug,
  });

  final String slug;
  final String nameAr;
  final String authorAr;
  final String descriptionAr;
  final bool isBundledOffline;
  final String? remoteSlug;

  static const muyassar = TafsirEdition(
    slug: 'ar-muyassar-local',
    nameAr: 'التفسير الميسّر',
    authorAr: 'مجمع الملك فهد لطباعة المصحف الشريف',
    descriptionAr:
        'تفسير ميسّر وموثّق مُدمج بالكامل داخل التطبيق للعمل دون إنترنت.',
    isBundledOffline: true,
  );

  static const saadi = TafsirEdition(
    slug: 'ar-tafseer-al-saddi',
    nameAr: 'تفسير السعدي',
    authorAr: 'الشيخ عبد الرحمن بن ناصر السعدي',
    descriptionAr:
        'تيسير الكريم الرحمن في تفسير كلام المنان بأسلوب سلس وتربوي.',
    isBundledOffline: false,
    remoteSlug: 'ar-tafseer-al-saddi',
  );

  static const ibnKathir = TafsirEdition(
    slug: 'ar-tafsir-ibn-kathir',
    nameAr: 'تفسير ابن كثير',
    authorAr: 'الحافظ إسماعيل بن عمر بن كثير',
    descriptionAr:
        'تفسير القرآن العظيم بالمأثور والأحاديث النبوية وأقوال السلف.',
    isBundledOffline: false,
    remoteSlug: 'ar-tafsir-ibn-kathir',
  );

  static const mukhtasar = TafsirEdition(
    slug: 'ar-tafsir-al-mukhtasar',
    nameAr: 'المختصر في التفسير',
    authorAr: 'مركز تفسير للدراسات القرآنية',
    descriptionAr: 'عبارات موجزة وواضحة تبيّن معاني الآيات ومقاصد السور.',
    isBundledOffline: false,
    remoteSlug: 'ar-tafsir-al-mukhtasar',
  );

  static const List<TafsirEdition> catalog = [
    muyassar,
    saadi,
    ibnKathir,
    mukhtasar,
  ];

  static TafsirEdition bySlug(String slug) {
    return catalog.firstWhere(
      (edition) => edition.slug == slug,
      orElse: () => muyassar,
    );
  }
}

/// Persisted download status for a single tafsir edition.
@immutable
final class TafsirEditionStatus {
  const TafsirEditionStatus({
    required this.edition,
    required this.cachedAyahCount,
    required this.isComplete,
  });

  final TafsirEdition edition;
  final int cachedAyahCount;
  final bool isComplete;
}

/// Single verse tafsir record displayed inside the Tafsir Bottom Sheet.
@immutable
final class TafsirVerse {
  const TafsirVerse({
    required this.edition,
    required this.surahId,
    required this.ayahNumber,
    required this.text,
  });

  final TafsirEdition edition;
  final int surahId;
  final int ayahNumber;
  final String text;
}
