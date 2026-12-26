import 'package:flutter/foundation.dart';

/// One parsed difficult Quran word meaning (`term : meaning`).
@immutable
final class GharibTerm {
  const GharibTerm({required this.term, required this.meaning});

  final String term;
  final String meaning;
}

/// Verified offline Gharib al-Quran vocabulary entry for one ayah.
@immutable
final class GharibEntry {
  const GharibEntry({
    required this.surahId,
    required this.ayahNumber,
    required this.rawText,
    required this.terms,
  });

  final int surahId;
  final int ayahNumber;
  final String rawText;
  final List<GharibTerm> terms;

  static List<GharibTerm> parseTerms(String raw) {
    final terms = <GharibTerm>[];
    for (final line in raw.split('\n')) {
      final trimmed = line.trim();
      if (trimmed.isEmpty) continue;
      final colonIdx = trimmed.indexOf(':');
      if (colonIdx > 0 && colonIdx < trimmed.length - 1) {
        final left = trimmed.substring(0, colonIdx).trim();
        final right = trimmed.substring(colonIdx + 1).trim();
        if (left.isNotEmpty && right.isNotEmpty) {
          terms.add(GharibTerm(term: left, meaning: right));
          continue;
        }
      }
      terms.add(GharibTerm(term: '', meaning: trimmed));
    }
    return terms;
  }
}

/// Verified offline Asbab al-Nuzul (Al-Wahidi) entry for one ayah.
@immutable
final class AsbabNuzulEntry {
  const AsbabNuzulEntry({
    required this.surahId,
    required this.ayahNumber,
    required this.text,
    required this.sourceAr,
  });

  final int surahId;
  final int ayahNumber;
  final String text;
  final String sourceAr;
}

/// On-demand downloadable Quran translation metadata.
@immutable
final class TranslationEdition {
  const TranslationEdition({
    required this.id,
    required this.nameAr,
    required this.nativeName,
    required this.languageCode,
    required this.authorLabel,
    required this.downloadUrl,
    required this.estimatedSizeMb,
  });

  final String id;
  final String nameAr;
  final String nativeName;
  final String languageCode;
  final String authorLabel;
  final String downloadUrl;
  final double estimatedSizeMb;

  bool get isRtl => languageCode == 'ar';

  static const TranslationEdition englishSahih = TranslationEdition(
    id: 'en_sahih',
    nameAr: 'الإنجليزية — صحيح إنترناشيونال',
    nativeName: 'English (Saheeh International)',
    languageCode: 'en',
    authorLabel: 'Saheeh International',
    downloadUrl: 'https://api.alquran.cloud/v1/quran/en.sahih',
    estimatedSizeMb: 1.6,
  );

  static const TranslationEdition frenchHamidullah = TranslationEdition(
    id: 'fr_hamidullah',
    nameAr: 'الفرنسية — محمد حميد الله',
    nativeName: 'Français (Muhammad Hamidullah)',
    languageCode: 'fr',
    authorLabel: 'Muhammad Hamidullah',
    downloadUrl: 'https://api.alquran.cloud/v1/quran/fr.hamidullah',
    estimatedSizeMb: 1.7,
  );

  static const List<TranslationEdition> catalog = <TranslationEdition>[
    englishSahih,
    frenchHamidullah,
  ];

  static TranslationEdition byId(String id) {
    return catalog.firstWhere((e) => e.id == id, orElse: () => englishSahih);
  }
}

/// Local cache state for one on-demand translation edition.
@immutable
final class TranslationEditionStatus {
  const TranslationEditionStatus({
    required this.edition,
    required this.isDownloaded,
    required this.sizeBytes,
  });

  final TranslationEdition edition;
  final bool isDownloaded;
  final int sizeBytes;
}
