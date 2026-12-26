import 'package:flutter/foundation.dart';

/// Offline authentic Ruqyah Shariah item (Quranic verse from Tanzil or Sahih Sunnah dua).
@immutable
final class RuqyahItem {
  const RuqyahItem({
    required this.id,
    required this.category,
    required this.categoryAr,
    required this.title,
    required this.isQuran,
    required this.text,
    required this.reference,
    required this.repeat,
    required this.source,
    required this.note,
  });

  factory RuqyahItem.fromJson(Map<String, dynamic> json) {
    return RuqyahItem(
      id: (json['id'] as String).trim(),
      category: (json['category'] as String).trim(),
      categoryAr: (json['categoryAr'] as String).trim(),
      title: (json['title'] as String).trim(),
      isQuran: json['isQuran'] == true,
      text: (json['text'] as String).trim(),
      reference: (json['reference'] as String).trim(),
      repeat: ((json['repeat'] as num?)?.toInt() ?? 1).clamp(1, 100),
      source: (json['source'] as String).trim(),
      note: (json['note'] as String? ?? '').trim(),
    );
  }

  final String id;
  final String category;
  final String categoryAr;
  final String title;
  final bool isQuran;
  final String text;
  final String reference;
  final int repeat;
  final String source;
  final String note;
}

/// Verified downloadable Ruqyah Shariah MP3 recording (HTTP 200 checked on archive.org).
@immutable
final class RuqyahAudioTrack {
  const RuqyahAudioTrack({
    required this.id,
    required this.titleAr,
    required this.reciterNameAr,
    required this.approxSizeLabel,
    required this.url,
  });

  final String id;
  final String titleAr;
  final String reciterNameAr;
  final String approxSizeLabel;
  final String url;

  static const List<RuqyahAudioTrack> catalog = <RuqyahAudioTrack>[
    RuqyahAudioTrack(
      id: 'ruqyah_manzil_alafasy',
      titleAr: 'آيات المنزل للتحصين والرقية',
      reciterNameAr: 'مشاري راشد العفاسي',
      approxSizeLabel: '17 م.ب',
      url: 'https://archive.org/download/al-ruqyah/Manzil%20By%20Mishaari%20Rasheed%20AlFasy.mp3',
    ),
    RuqyahAudioTrack(
      id: 'ruqyah_ajmi',
      titleAr: 'الرقية الشرعية الكاملة',
      reciterNameAr: 'أحمد بن علي العجمي',
      approxSizeLabel: '60 م.ب',
      url: 'https://archive.org/download/al-ruqyah/Al%20Ruqyah%20Al%20Shariah%20Full%20by%20Sheikh%20Ahmed%20Bin%20Ali%20Al-Ajamy.mp3',
    ),
    RuqyahAudioTrack(
      id: 'ruqyah_abdulbasit',
      titleAr: 'الرقية الشرعية الكاملة',
      reciterNameAr: 'عبد الباسط عبد الصمد',
      approxSizeLabel: '75 م.ب',
      url: 'https://archive.org/download/al-ruqyah/Al%20Ruqyah%20Al%20Shariah%20Full%20by%20Sheikh%20Abdel%20Baset%20Abdel%20Samad.mp3',
    ),
    RuqyahAudioTrack(
      id: 'ruqyah_sudais',
      titleAr: 'الرقية الشرعية الكاملة',
      reciterNameAr: 'عبد الرحمن السديس',
      approxSizeLabel: '78 م.ب',
      url: 'https://archive.org/download/al-ruqyah/Al%20Ruqyah%20Al%20Shariah%20Full%20by%20Sheikh%20Abdel%20Rahman%20Al-Sudais.mp3',
    ),
    RuqyahAudioTrack(
      id: 'ruqyah_maher',
      titleAr: 'الرقية الشرعية الكاملة',
      reciterNameAr: 'ماهر المعيقلي',
      approxSizeLabel: '87 م.ب',
      url: 'https://archive.org/download/al-ruqyah/Al%20Ruqyah%20Al%20Shariah%20Full%20By%20Sheikh%20Maher%20Al%20Muaiqly.mp3',
    ),
    RuqyahAudioTrack(
      id: 'ruqyah_ghamdi',
      titleAr: 'الرقية الشرعية الكاملة',
      reciterNameAr: 'سعد الغامدي',
      approxSizeLabel: '141 م.ب',
      url: 'https://archive.org/download/al-ruqyah/Al%20Ruqyah%20Al%20Shariah%20Full%20By%20Sheikh%20Saad%20Al%20Ghamdi.mp3',
    ),
  ];
}
