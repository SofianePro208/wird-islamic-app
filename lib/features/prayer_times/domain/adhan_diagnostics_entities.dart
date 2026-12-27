import 'package:flutter/foundation.dart';

/// Live snapshot of Android permissions & power restrictions that impact
/// reliable background Adhan alarms, floating adhkar, and Mosque DND.
@immutable
final class AdhanDiagnosticsStatus {
  const AdhanDiagnosticsStatus({
    required this.isIgnoringBatteryOptimizations,
    required this.canScheduleExactAlarms,
    required this.notificationsEnabled,
    required this.overlayPermissionGranted,
    required this.dndPermissionGranted,
    this.manufacturer = '',
    this.brand = '',
    this.model = '',
    this.sdkInt = 0,
  });

  final bool isIgnoringBatteryOptimizations;
  final bool canScheduleExactAlarms;
  final bool notificationsEnabled;
  final bool overlayPermissionGranted;
  final bool dndPermissionGranted;
  final String manufacturer;
  final String brand;
  final String model;
  final int sdkInt;

  bool get isAllCriticalReady =>
      notificationsEnabled &&
      canScheduleExactAlarms &&
      isIgnoringBatteryOptimizations;

  bool get hasCriticalMissing => !isAllCriticalReady;

  int get readyCriticalCount =>
      (notificationsEnabled ? 1 : 0) +
      (canScheduleExactAlarms ? 1 : 0) +
      (isIgnoringBatteryOptimizations ? 1 : 0);

  String get deviceSummary {
    final m = manufacturer.trim();
    final mod = model.trim();
    if (m.isEmpty && mod.isEmpty) {
      return 'جهاز أندرويد';
    }
    if (m.isEmpty) {
      return mod;
    }
    if (mod.isEmpty || mod.toLowerCase().startsWith(m.toLowerCase())) {
      return mod.isEmpty ? m : mod;
    }
    return '$m $mod';
  }

  factory AdhanDiagnosticsStatus.fromPlatformMap(Map<Object?, Object?> map) {
    return AdhanDiagnosticsStatus(
      isIgnoringBatteryOptimizations:
          map['isIgnoringBatteryOptimizations'] == true,
      canScheduleExactAlarms: map['canScheduleExactAlarms'] == true,
      notificationsEnabled: map['notificationsEnabled'] == true,
      overlayPermissionGranted: map['overlayPermissionGranted'] == true,
      dndPermissionGranted: map['dndPermissionGranted'] == true,
      manufacturer: (map['manufacturer'] as String?) ?? '',
      brand: (map['brand'] as String?) ?? '',
      model: (map['model'] as String?) ?? '',
      sdkInt: (map['sdkInt'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Manufacturer-specific background execution guidance for Arabic Android users.
@immutable
final class OemBatteryGuidance {
  const OemBatteryGuidance({
    required this.vendorKey,
    required this.vendorTitleAr,
    required this.summaryAr,
    required this.stepsAr,
  });

  final String vendorKey;
  final String vendorTitleAr;
  final String summaryAr;
  final List<String> stepsAr;

  static OemBatteryGuidance forDevice({
    required String manufacturer,
    String brand = '',
  }) {
    final probe = '${manufacturer.toLowerCase()} ${brand.toLowerCase()}';

    if (probe.contains('xiaomi') ||
        probe.contains('redmi') ||
        probe.contains('poco')) {
      return const OemBatteryGuidance(
        vendorKey: 'xiaomi',
        vendorTitleAr: 'Xiaomi / Redmi / POCO (MIUI • HyperOS)',
        summaryAr: 'تُوقف واجهة MIUI/HyperOS منبهات الخلفية بقوة ما لم يُسمح بالتشغيل التلقائي وإلغاء القيود.',
        stepsAr: <String>[
          'افتح إعدادات التطبيق ← «التشغيل التلقائي في الخلفية» وفعّله لتطبيق «وِرد».',
          'من قسم «توفير البطارية» اختر «لا توجد قيود» (No restrictions).',
          'يُفضّل قفل التطبيق في شاشة التطبيقات الحديثة لتجنب إغلاقه القسري.',
        ],
      );
    }

    if (probe.contains('samsung')) {
      return const OemBatteryGuidance(
        vendorKey: 'samsung',
        vendorTitleAr: 'Samsung (One UI)',
        summaryAr: 'قد يضع نظام Samsung التطبيق في وضع السكون العميق إذا لم يُضف لقائمة الاستثناء.',
        stepsAr: <String>[
          'افتح إعدادات التطبيق ← «البطارية» ← اختر «غير مقيّد» (Unrestricted).',
          'من الإعدادات ← العناية بالجهاز ← البطارية ← حدود استخدام الخلفية، أضف «وِرد» إلى «التطبيقات التي لا تدخل وضع السكون أبداً».',
        ],
      );
    }

    if (probe.contains('vivo') || probe.contains('iqoo')) {
      return const OemBatteryGuidance(
        vendorKey: 'vivo',
        vendorTitleAr: 'Vivo / iQOO (Funtouch • OriginOS)',
        summaryAr: 'يتطلب Vivo السماح بالتشغيل التلقائي واستهلاك الطاقة العالي في الخلفية لاستمرار الأذان.',
        stepsAr: <String>[
          'افتح iManager أو إعدادات البطارية ← «التشغيل التلقائي» وفعّل «وِرد».',
          'فعّل «استهلاك الطاقة العالي في الخلفية» (Allow high background power consumption).',
        ],
      );
    }

    if (probe.contains('oppo') ||
        probe.contains('realme') ||
        probe.contains('oneplus')) {
      return const OemBatteryGuidance(
        vendorKey: 'oppo',
        vendorTitleAr: 'OPPO / Realme / OnePlus (ColorOS • OxygenOS)',
        summaryAr: 'قد تمنع إدارة البطارية المنبهات الدقيقة بعد فترة من عدم فتح التطبيق.',
        stepsAr: <String>[
          'افتح إعدادات التطبيق ← «استخدام البطارية» ← فعّل «السماح بالنشاط في الخلفية» و«السماح بالتشغيل التلقائي».',
          'من إعدادات النظام ← البطارية ← عطّل تحسين السكون لتطبيق «وِرد».',
        ],
      );
    }

    if (probe.contains('huawei') || probe.contains('honor')) {
      return const OemBatteryGuidance(
        vendorKey: 'huawei',
        vendorTitleAr: 'Huawei / Honor (EMUI • MagicOS)',
        summaryAr: 'اضبط إدارة تشغيل التطبيق يدوياً لضمان بقاء جدولة الأذان نشطة بعد قفل الشاشة.',
        stepsAr: <String>[
          'افتح الإعدادات ← البطارية ← «تشغيل التطبيقات» (App Launch).',
          'ابحث عن «وِرد» وحوّل الخيار من تلقائي إلى يدوي مع تفعيل: التشغيل التلقائي، التشغيل الثانوي، والعمل في الخلفية.',
        ],
      );
    }

    return const OemBatteryGuidance(
      vendorKey: 'generic',
      vendorTitleAr: 'إرشادات عامة لأندرويد',
      summaryAr: 'لضمان انطلاق الأذان بدقة في وقته، تأكد من إيقاف قيود البطارية ومنح إذن المنبهات الدقيقة.',
      stepsAr: <String>[
        'افتح إعدادات التطبيق ← البطارية ← اختر «غير مقيّد» أو «بدون تحسين».',
        'تأكد من السماح بالإشعارات والأصوات وعدم كتم قناة «وِرد — الأذان».',
        'استخدم زر «اختبار تنبيه الأذان الآن» أدناه بعد قفل الشاشة للتحقق الفعلي.',
      ],
    );
  }
}
