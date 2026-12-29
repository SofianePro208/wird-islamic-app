import 'package:material_ui/material_ui.dart';

import '../../../app/router/app_router.dart';
import '../../../core/platform/platform_capabilities.dart';
import '../../../core/utils/arabic_normalizer.dart';

/// Four clean top-level buckets organizing the Home Tools & Library portal.
enum ToolCategory {
  quranAndHifz('القرآن والحفظ', Icons.menu_book_rounded),
  worshipAndSeasons('العبادات والمواسم', Icons.mosque_rounded),
  libraryAndFamily('المكتبة والأسرة', Icons.auto_stories_rounded),
  toolsAndCustomize('الأدوات والتخصيص', Icons.tune_rounded);

  const ToolCategory(this.labelAr, this.icon);
  final String labelAr;
  final IconData icon;
}

/// Typed catalog entry powering both the 4-category Tools Hub and Universal Search.
@immutable
final class AppToolEntry {
  const AppToolEntry({
    required this.id,
    required this.titleAr,
    required this.subtitleAr,
    required this.badgeLabel,
    required this.route,
    required this.category,
    required this.icon,
    this.isTabRoute = false,
    this.androidOnly = false,
    this.keywords = '',
  });

  final String id;
  final String titleAr;
  final String subtitleAr;
  final String badgeLabel;
  final String route;
  final ToolCategory category;
  final IconData icon;
  final bool isTabRoute;
  final bool androidOnly;
  final String keywords;

  bool matchesNormalized(String normalizedQuery) {
    if (normalizedQuery.isEmpty) {
      return true;
    }
    final hay = ArabicNormalizer.normalizeForSearch(
      '$titleAr $subtitleAr $keywords ${category.labelAr}',
    );
    return hay.contains(normalizedQuery);
  }
}

/// Complete registry of Wird features grouped into 4 clean, scannable categories.
abstract final class ToolsCatalog {
  static const List<AppToolEntry> all = <AppToolEntry>[
    // 1. القرآن والحفظ
    AppToolEntry(
      id: 'mushaf_scanned',
      titleAr: 'المصحف الورقي المصوّر',
      subtitleAr: 'طبعات المدينة والتجويد لروايتي حفص وورش مع التحميل Offline',
      badgeLabel: 'ورقي',
      route: AppRoutes.quranScanned,
      category: ToolCategory.quranAndHifz,
      icon: Icons.auto_stories_outlined,
      keywords: 'مصحف ورقي مصور طبعات تجويد المدينة',
    ),
    AppToolEntry(
      id: 'khatmah',
      titleAr: 'مُخطّط الختمة الذكي',
      subtitleAr: 'تقسيم الختمة وإعادة التوزيع الذكي لورد اليوم',
      badgeLabel: 'حفظ',
      route: AppRoutes.quranKhatmah,
      category: ToolCategory.quranAndHifz,
      icon: Icons.auto_graph_rounded,
      keywords: 'ختمة ختم القران ورد اليوم',
    ),
    AppToolEntry(
      id: 'memorization',
      titleAr: 'المراجعة الذكية للحفظ (SM-2)',
      subtitleAr: 'جدولة مراجعة السور المحفوظة وتنبيه يومي اختياري',
      badgeLabel: 'SM-2',
      route: AppRoutes.quranMemorization,
      category: ToolCategory.quranAndHifz,
      icon: Icons.psychology_outlined,
      keywords: 'حفظ مراجعة متباعدة متشابهات تسميع',
    ),
    AppToolEntry(
      id: 'tadabbur',
      titleAr: 'دفتر التدبر والملاحظات',
      subtitleAr: 'ملاحظاتك الشخصية على الآيات مع الوسوم والتصدير',
      badgeLabel: 'خاص',
      route: AppRoutes.quranTadabbur,
      category: ToolCategory.quranAndHifz,
      icon: Icons.edit_note_rounded,
      keywords: 'تدبر ملاحظات خواطر',
    ),
    AppToolEntry(
      id: 'audio_library',
      titleAr: 'مكتبة القرآن الصوتي MP3',
      subtitleAr: '34 قارئاً ومصحفاً (حفص وورش) بصور القراء وقوائم التشغيل',
      badgeLabel: 'MP3',
      route: AppRoutes.audioLibrary,
      category: ToolCategory.quranAndHifz,
      icon: Icons.library_music_outlined,
      keywords: 'صوت تلاوة قراء mp3 تحميل الحصري المنشاوي القزابري',
    ),
    AppToolEntry(
      id: 'live_radio',
      titleAr: 'إذاعات القرآن المباشرة',
      subtitleAr: 'بث مباشر من مكة والقاهرة والجزائر، التفسير والرقية والسيرة',
      badgeLabel: 'مباشر',
      route: AppRoutes.liveRadio,
      category: ToolCategory.quranAndHifz,
      icon: Icons.radio_rounded,
      keywords: 'اذاعة راديو مباشر مكة القاهرة الجزائر',
    ),

    // 2. العبادات والمواسم
    AppToolEntry(
      id: 'qibla',
      titleAr: 'بوصلة القبلة',
      subtitleAr: 'تحديد دقيق لاتجاه الكعبة مع تصحيح الانحراف المغناطيسي',
      badgeLabel: 'دقيق',
      route: AppRoutes.qibla,
      category: ToolCategory.worshipAndSeasons,
      icon: Icons.explore_rounded,
      keywords: 'قبلة كعبة بوصلة اتجاه',
    ),
    AppToolEntry(
      id: 'worship_tracker',
      titleAr: 'متتبع العبادات اليومي',
      subtitleAr: 'متابعة الصلوات الخمس والسنن والأوراد وسلسلة الالتزام',
      badgeLabel: 'خاص',
      route: AppRoutes.worshipTracker,
      category: ToolCategory.worshipAndSeasons,
      icon: Icons.checklist_rounded,
      keywords: 'متتبع عبادات صلوات سنن ضحى وتر صيام',
    ),
    AppToolEntry(
      id: 'ramadan',
      titleAr: 'وضع رمضان والإمساكية',
      subtitleAr: 'عداد الإفطار/الإمساك، إمساكية PDF/PNG، وخطط الختم',
      badgeLabel: 'موسمي',
      route: AppRoutes.ramadan,
      category: ToolCategory.worshipAndSeasons,
      icon: Icons.nights_stay_outlined,
      keywords: 'رمضان امساكية افطار سحور تراويح',
    ),
    AppToolEntry(
      id: 'qada',
      titleAr: 'متتبع القضاء (الصيام والصلوات)',
      subtitleAr: 'تسجيل الأيام والصلوات الفائتة مع السبب والسجل والتذكير',
      badgeLabel: 'خاص',
      route: AppRoutes.qada,
      category: ToolCategory.worshipAndSeasons,
      icon: Icons.event_repeat_outlined,
      keywords: 'قضاء صيام صلاة فائتة دين',
    ),
    AppToolEntry(
      id: 'zakat',
      titleAr: 'حاسبة الزكاة',
      subtitleAr: 'النقود والذهب (24/21/18) والفضة والتجارة والديون',
      badgeLabel: 'محلي',
      route: AppRoutes.zakat,
      category: ToolCategory.worshipAndSeasons,
      icon: Icons.calculate_outlined,
      keywords: 'زكاة نصاب ذهب فضة دينار جزائري مال',
    ),
    AppToolEntry(
      id: 'tasbih',
      titleAr: 'المسبحة الإلكترونية',
      subtitleAr: 'عدّاد محفوظ محلياً مع أهداف وأذكار مخصصة واهتزاز',
      badgeLabel: 'محلي',
      route: AppRoutes.tasbih,
      category: ToolCategory.worshipAndSeasons,
      icon: Icons.radio_button_checked_rounded,
      keywords: 'مسبحة تسبيح سبحة ذكر عداد',
    ),
    AppToolEntry(
      id: 'hijri',
      titleAr: 'التقويم الهجري والمناسبات',
      subtitleAr: 'تعديل الرؤية (-2 إلى +2) وأيام العيد وعرفة وعاشوراء',
      badgeLabel: 'محلي',
      route: AppRoutes.hijriCalendar,
      category: ToolCategory.worshipAndSeasons,
      icon: Icons.calendar_month_rounded,
      keywords: 'هجري تقويم مناسبات عيد عرفة عاشوراء',
    ),

    // 3. المكتبة والأسرة
    AppToolEntry(
      id: 'hadith',
      titleAr: 'الأربعون النووية',
      subtitleAr: '42 حديثاً كاملاً بالشرح والفوائد والمفضلة ومشاركة كصورة',
      badgeLabel: 'محلي',
      route: AppRoutes.hadith,
      category: ToolCategory.libraryAndFamily,
      icon: Icons.menu_book_outlined,
      keywords: 'حديث احاديث الاربعون النووية سنة',
    ),
    AppToolEntry(
      id: 'asma_allah',
      titleAr: 'أسماء الله الحسنى',
      subtitleAr: '99 اسماً بالتشكيل الصحيح والمعاني والدلالات الإيمانية',
      badgeLabel: 'محلي',
      route: AppRoutes.asmaAllah,
      category: ToolCategory.libraryAndFamily,
      icon: Icons.brightness_7_outlined,
      keywords: 'اسماء الله الحسنى 99',
    ),
    AppToolEntry(
      id: 'ruqyah',
      titleAr: 'الرقية الشرعية الشاملة',
      subtitleAr: 'آيات وأدعية نبوية صحيحة + استماع وتحميل محلي لعدة قراء',
      badgeLabel: 'محلي',
      route: AppRoutes.ruqyah,
      category: ToolCategory.libraryAndFamily,
      icon: Icons.health_and_safety_outlined,
      keywords: 'رقية شرعية شفاء دعاء تحصين',
    ),
    AppToolEntry(
      id: 'manasik',
      titleAr: 'دليل العمرة والحج والفقه',
      subtitleAr: 'خطوات المناسك، عداد الطواف والسعي، وسجود السهو والتلاوة',
      badgeLabel: 'محلي',
      route: AppRoutes.manasik,
      category: ToolCategory.libraryAndFamily,
      icon: Icons.mosque_outlined,
      keywords: 'عمرة حج مناسك طواف سعي سجود السهو',
    ),
    AppToolEntry(
      id: 'knowledge_library',
      titleAr: 'المكتبة المعرفية',
      subtitleAr: 'السيرة النبوية، قصص الأنبياء، وفقه العبادات (س/ج) Offline',
      badgeLabel: 'محلي',
      route: AppRoutes.knowledgeLibrary,
      category: ToolCategory.libraryAndFamily,
      icon: Icons.auto_stories_rounded,
      keywords: 'سيرة نبوية قصص الانبياء فقه طهارة وضوء صلاة صيام',
    ),
    AppToolEntry(
      id: 'kids_corner',
      titleAr: 'ركن الطفل المسلم',
      subtitleAr:
          'المصحف المعلّم لجزء عمّ (37 سورة)، نجوم وأوسمة، وأذكار الطفل',
      badgeLabel: 'للعائلة',
      route: AppRoutes.kidsCorner,
      category: ToolCategory.libraryAndFamily,
      icon: Icons.child_care_rounded,
      keywords: 'طفل اطفال جزء عم معلم تلقين نجوم اوسمة',
    ),

    // 4. الأدوات والتخصيص
    AppToolEntry(
      id: 'floating_adhkar',
      titleAr: 'الأذكار العائمة',
      subtitleAr: 'بطاقة ذكر هادئة فوق التطبيقات مع ساعات الهدوء',
      badgeLabel: 'أداة',
      route: AppRoutes.floatingAdhkar,
      category: ToolCategory.toolsAndCustomize,
      icon: Icons.layers_outlined,
      androidOnly: true,
      keywords: 'اذكار عائمة فوق التطبيقات',
    ),
    AppToolEntry(
      id: 'widget_studio',
      titleAr: 'استوديو تخصيص الويدجت',
      subtitleAr: 'تحكّم بألوان وشفافية الويدجت الـ 8 مع معاينة حية',
      badgeLabel: 'أداة',
      route: AppRoutes.widgetStudio,
      category: ToolCategory.toolsAndCustomize,
      icon: Icons.widgets_outlined,
      androidOnly: true,
      keywords: 'ويدجت شاشة رئيسية شفافية الوان',
    ),
    AppToolEntry(
      id: 'mosque_dnd',
      titleAr: 'الوضع الصامت للمسجد',
      subtitleAr: 'تفعيل عدم الإزعاج تلقائياً وقت الصلاة واستعادة الرنين',
      badgeLabel: 'أداة',
      route: AppRoutes.mosqueDnd,
      category: ToolCategory.toolsAndCustomize,
      icon: Icons.do_not_disturb_on_outlined,
      androidOnly: true,
      keywords: 'صامت مسجد عدم ازعاج dnd',
    ),
    AppToolEntry(
      id: 'privacy_lock',
      titleAr: 'قفل الخصوصية (بصمة/PIN)',
      subtitleAr: 'حماية متتبع العبادات والقضاء ودفتر التدبر',
      badgeLabel: 'أمان',
      route: AppRoutes.privacyLock,
      category: ToolCategory.toolsAndCustomize,
      icon: Icons.lock_outline_rounded,
      keywords: 'قفل خصوصية بصمة رمز pin امان',
    ),
    AppToolEntry(
      id: 'backup',
      titleAr: 'النسخ الاحتياطي والاستعادة',
      subtitleAr: 'تصدير واستيراد بياناتك محلياً بصيغة JSON موثقة',
      badgeLabel: 'بيانات',
      route: AppRoutes.backup,
      category: ToolCategory.toolsAndCustomize,
      icon: Icons.backup_outlined,
      keywords: 'نسخ احتياطي استعادة backup json',
    ),
    AppToolEntry(
      id: 'home_customize',
      titleAr: 'تخصيص الشاشة الرئيسية',
      subtitleAr: 'ترتيب البطاقات بالسحب والإفلات وإظهارها أو إخفاؤها',
      badgeLabel: 'تخصيص',
      route: AppRoutes.homeCustomize,
      category: ToolCategory.toolsAndCustomize,
      icon: Icons.dashboard_customize_outlined,
      keywords: 'تخصيص الرئيسية ترتيب بطاقات',
    ),
    AppToolEntry(
      id: 'senior_settings',
      titleAr: 'وضع كبار السن والثيمات',
      subtitleAr:
          'واجهة كبيرة عالية التباين، الثيمات الثمانية، وإعدادات الخطوط',
      badgeLabel: 'تخصيص',
      route: AppRoutes.settings,
      category: ToolCategory.toolsAndCustomize,
      icon: Icons.accessibility_new_rounded,
      isTabRoute: true,
      keywords: 'كبار السن ضعاف البصر ثيمات الوان خط material you',
    ),
  ];

  static List<AppToolEntry> get available => all
      .where((t) => !t.androidOnly || PlatformCapabilities.currentIsAndroid)
      .toList(growable: false);

  static AppToolEntry? byId(String id) {
    for (final entry in available) {
      if (entry.id == id) {
        return entry;
      }
    }
    return null;
  }

  static List<AppToolEntry> byCategory(ToolCategory category) =>
      available.where((t) => t.category == category).toList(growable: false);
}
