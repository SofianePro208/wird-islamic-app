import 'dart:convert';

import 'package:flutter/foundation.dart';

/// All customizable dashboard cards displayed on [HomeScreen].
enum HomeCardId {
  ramadanBanner('وضع رمضان والإمساكية', 'يظهر تلقائياً عند تفعيل وضع رمضان'),
  smartContext(
    'البطاقة السياقية الذكية',
    'تتبدل تلقائياً حسب الوقت ويوم الجمعة',
  ),
  nextPrayer(
    'الصلاة القادمة والعداد',
    'وقت الصلاة القادمة والمدينة والعداد التنازلي',
  ),
  quickWird('الورد السريع', 'آية الكرسي، سورة الملك، وسورة الكهف'),
  khatmahProgress(
    'تقدم الختمة اليومية',
    'متابعة نسبة إنجاز الختمة والانتقال لورد اليوم',
  ),
  dailyHadith('حديث اليوم', 'حديث يومي من الأربعين النووية'),
  dailyAyah('آية اليوم', 'آية يومية مختارة من المصحف الموثّق'),
  memorizationDue(
    'مراجعة الحفظ المستحقة',
    'عدد السور المستحقة للمراجعة الذكية SM-2',
  ),
  worshipTracker(
    'متتبع العبادات اليومي',
    'ملخص صلوات وأوراد اليوم بخصوصية كاملة',
  ),
  libraryPortal(
    'بوابة المكتبة والأدوات',
    'الإذاعات، الرقية، المناسك، الحديث، الأسماء، الزكاة، الطفل، والمكتبة',
  );

  const HomeCardId(this.labelAr, this.subtitleAr);
  final String labelAr;
  final String subtitleAr;

  static HomeCardId? fromKey(String key) {
    for (final value in HomeCardId.values) {
      if (value.name == key) {
        return value;
      }
    }
    return null;
  }
}

/// Persisted order and visibility configuration for the Modular Home Dashboard.
@immutable
final class HomeLayoutConfig {
  const HomeLayoutConfig({
    required this.order,
    this.hidden = const <HomeCardId>{},
  });

  static const String storageKey = 'home_layout_config_v1';

  static const List<HomeCardId> defaultOrder = <HomeCardId>[
    HomeCardId.ramadanBanner,
    HomeCardId.nextPrayer,
    HomeCardId.smartContext,
    HomeCardId.dailyHadith,
    HomeCardId.dailyAyah,
    HomeCardId.quickWird,
    HomeCardId.khatmahProgress,
    HomeCardId.memorizationDue,
    HomeCardId.worshipTracker,
    HomeCardId.libraryPortal,
  ];

  factory HomeLayoutConfig.defaults() =>
      const HomeLayoutConfig(order: defaultOrder);

  final List<HomeCardId> order;
  final Set<HomeCardId> hidden;

  bool isVisible(HomeCardId id) => !hidden.contains(id);

  List<HomeCardId> get visibleCards =>
      order.where((id) => !hidden.contains(id)).toList(growable: false);

  HomeLayoutConfig toggleVisibility(HomeCardId id, {required bool visible}) {
    final nextHidden = Set<HomeCardId>.of(hidden);
    if (visible) {
      nextHidden.remove(id);
    } else {
      nextHidden.add(id);
    }
    return HomeLayoutConfig(
      order: order,
      hidden: Set<HomeCardId>.unmodifiable(nextHidden),
    );
  }

  /// Moves item at [oldIndex] to [newIndex]. When [alreadyAdjusted] is `false`
  /// (legacy `onReorder` semantics), decrements [newIndex] when moving downward;
  /// when `true` (`onReorderItem` semantics), uses [newIndex] directly.
  HomeLayoutConfig reorder(
    int oldIndex,
    int newIndex, {
    bool alreadyAdjusted = false,
  }) {
    if (oldIndex < 0 || oldIndex >= order.length) {
      return this;
    }
    var target = newIndex;
    if (!alreadyAdjusted && target > oldIndex) {
      target -= 1;
    }
    target = target.clamp(0, order.length - 1);
    final next = List<HomeCardId>.of(order);
    final moved = next.removeAt(oldIndex);
    next.insert(target, moved);
    return HomeLayoutConfig(order: List.unmodifiable(next), hidden: hidden);
  }

  String toJsonString() => jsonEncode(<String, Object>{
    'order': order.map((e) => e.name).toList(growable: false),
    'hidden': (hidden.map((e) => e.name).toList()..sort()),
  });

  static HomeLayoutConfig fromJsonString(String? raw) {
    if (raw == null || raw.trim().isEmpty) {
      return HomeLayoutConfig.defaults();
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) {
        return HomeLayoutConfig.defaults();
      }
      final seen = <HomeCardId>{};
      final parsedOrder = <HomeCardId>[];
      final rawOrder = decoded['order'];
      if (rawOrder is List) {
        for (final entry in rawOrder) {
          if (entry is String) {
            final id = HomeCardId.fromKey(entry);
            if (id != null && seen.add(id)) {
              parsedOrder.add(id);
            }
          }
        }
      }
      for (final id in defaultOrder) {
        if (seen.add(id)) {
          parsedOrder.add(id);
        }
      }
      final parsedHidden = <HomeCardId>{};
      final rawHidden = decoded['hidden'];
      if (rawHidden is List) {
        for (final entry in rawHidden) {
          if (entry is String) {
            final id = HomeCardId.fromKey(entry);
            if (id != null) {
              parsedHidden.add(id);
            }
          }
        }
      }
      return HomeLayoutConfig(
        order: List.unmodifiable(parsedOrder),
        hidden: Set.unmodifiable(parsedHidden),
      );
    } on Object {
      return HomeLayoutConfig.defaults();
    }
  }
}
