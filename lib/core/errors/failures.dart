/// Domain-level sealed failure hierarchy returned across repositories and use cases.
///
/// Every failure carries a clear Arabic [message] safe to display directly to
/// users and a stable [code] for diagnostics or conditional UI recovery actions.
sealed class Failure {
  const Failure({required this.message, required this.code, this.cause});

  final String message;
  final String code;
  final Object? cause;

  @override
  String toString() => '$runtimeType(code: $code, message: $message)';
}

final class NetworkFailure extends Failure {
  const NetworkFailure({
    required super.message,
    required super.code,
    super.cause,
  });

  const NetworkFailure.noConnection()
    : super(
        code: 'network_no_connection',
        message: 'لا يوجد اتصال بالإنترنت حالياً. يمكنك متابعة استخدام الميزات المتوفرة دون إنترنت.',
      );

  const NetworkFailure.timeout()
    : super(
        code: 'network_timeout',
        message: 'انتهت مهلة الاتصال بالخادم. يرجى المحاولة مرة أخرى.',
      );

  const NetworkFailure.server({int? statusCode, super.cause})
    : super(
        code: 'network_server_error',
        message: statusCode != null
            ? 'تعذّر إتمام الطلب من الخادم (رمز $statusCode). يرجى المحاولة لاحقاً.'
            : 'تعذّر إتمام الطلب من الخادم. يرجى المحاولة لاحقاً.',
      );
}

final class StorageFailure extends Failure {
  const StorageFailure({
    super.message = 'تعذّر الوصول إلى التخزين المحلي في الجهاز.',
    super.code = 'storage_error',
    super.cause,
  });
}

final class LocationFailure extends Failure {
  const LocationFailure({
    required super.message,
    required super.code,
    super.cause,
  });

  const LocationFailure.serviceDisabled()
    : super(
        code: 'location_service_disabled',
        message:
            'خدمة تحديد الموقع (GPS) متوقفة. فعّلها أو اختر مدينتك يدوياً.',
      );

  const LocationFailure.permissionDenied()
    : super(
        code: 'location_permission_denied',
        message:
            'تم رفض صلاحية الموقع. يمكنك منح الصلاحية أو اختيار مدينتك يدوياً.',
      );

  const LocationFailure.permissionDeniedForever()
    : super(
        code: 'location_permission_denied_forever',
        message: 'صلاحية الموقع مرفوضة بشكل دائم. افتح إعدادات الجهاز أو اختر مدينتك يدوياً.',
      );
}

final class SensorFailure extends Failure {
  const SensorFailure({
    required super.message,
    required super.code,
    super.cause,
  });

  const SensorFailure.compassUnavailable()
    : super(
        code: 'compass_unavailable',
        message: 'هذا الجهاز لا يحتوي على مستشعر بوصلة مغناطيسية. سنعرض لك زاوية القبلة رقمياً.',
      );
}

final class NotificationFailure extends Failure {
  const NotificationFailure({
    required super.message,
    required super.code,
    super.cause,
  });

  const NotificationFailure.permissionDenied()
    : super(
        code: 'notification_permission_denied',
        message: 'تم رفض صلاحية الإشعارات، لذا لن تصل تنبيهات الأذان.',
      );
}

final class AudioFailure extends Failure {
  const AudioFailure({
    super.message = 'تعذّر تشغيل التلاوة الصوتية حالياً.',
    super.code = 'audio_error',
    super.cause,
  });
}

final class ValidationFailure extends Failure {
  const ValidationFailure({
    required super.message,
    super.code = 'validation_error',
    super.cause,
  });
}

final class UnexpectedFailure extends Failure {
  const UnexpectedFailure({
    super.message = 'حدث خطأ غير متوقع. يرجى المحاولة مرة أخرى.',
    super.code = 'unexpected_error',
    super.cause,
  });
}
