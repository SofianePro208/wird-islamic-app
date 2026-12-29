import '../../prayer_times/domain/prayer_entities.dart';

/// Pure Traveler Mode rules and verified Prophetic travel supplication & Fiqh summary.
abstract final class TravelerModeGuide {
  /// Sahih Muslim 1342 (Sunan / Hisn al-Muslim).
  static const String travelDuaTitleAr = 'دعاء السفر';
  static const String travelDuaAr =
      'اللَّهُ أَكْبَرُ، اللَّهُ أَكْبَرُ، اللَّهُ أَكْبَرُ، سُبْحَانَ الَّذِي سَخَّرَ لَنَا هَذَا وَمَا كُنَّا لَهُ مُقْرِنِينَ وَإِنَّا إِلَى رَبِّنَا لَمُنْقَلِبُونَ. '
      'اللَّهُمَّ إِنَّا نَسْأَلُكَ فِي سَفَرِنَا هَذَا الْبِرَّ وَالتَّقْوَى، وَمِنَ الْعَمَلِ مَا تَرْضَى، '
      'اللَّهُمَّ هَوِّنْ عَلَيْنَا سَفَرَنَا هَذَا وَاطْوِ عَنَّا بُعْدَهُ، '
      'اللَّهُمَّ أَنْتَ الصَّاحِبُ فِي السَّفَرِ، وَالْخَلِيفَةُ فِي الأَهْلِ، '
      'اللَّهُمَّ إِنِّي أَعُوذُ بِكَ مِنْ وَعْثَاءِ السَّفَرِ، وَكَآبَةِ الْمَنْظَرِ، وَسُوءِ الْمُنْقَلَبِ فِي الْمَالِ وَالأَهْلِ.';
  static const String travelDuaSourceAr = 'رواه مسلم (1342)';

  static const List<({String title, String body})> fiqhSummary = [
    (
      title: 'قصر الصلاة الرباعية',
      body: 'تُقصر الصلوات الرباعية (الظهر، العصر، العشاء) من أربع ركعات إلى ركعتين في السفر، بينما تبقى الفجر ركعتين والمغرب ثلاث ركعات.',
    ),
    (
      title: 'جمع التقديم',
      body: 'يجوز الجمع بين الظهر والعصر في وقت الظهر، وبين المغرب والعشاء في وقت المغرب، مع تقديم الأولى ثم الثانية متتابعتين.',
    ),
    (
      title: 'جمع التأخير',
      body: 'يجوز تأخير الظهر لتُصلّى مع العصر في وقت العصر، وتأخير المغرب لتُصلّى مع العشاء في وقت العشاء عند الحاجة أو المشقة في السفر.',
    ),
    (
      title: 'النية ومسافة السفر',
      body: 'يبدأ الترخص بمغادرة عمران بلدك؛ وللتحقق من المسافة والمدة المعتبرة في مذهبك يُرجع إلى أهل العلم الموثوقين.',
    ),
  ];

  /// Returns `true` for 4-rakah prayers eligible for Qasr (Dhuhr, Asr, Isha).
  static bool isShortenable(PrayerType prayer) {
    return prayer == PrayerType.dhuhr ||
        prayer == PrayerType.asr ||
        prayer == PrayerType.isha;
  }

  static String rakahLabelForTraveler(PrayerType prayer) {
    if (isShortenable(prayer)) {
      return 'قصر: ركعتان';
    }
    return switch (prayer) {
      PrayerType.fajr => 'ركعتان (لا قصر)',
      PrayerType.maghrib => '3 ركعات (لا قصر)',
      PrayerType.sunrise => '',
      _ => '',
    };
  }
}
