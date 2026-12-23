import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:dio/dio.dart';

import '../constants/app_constants.dart';
import '../errors/failures.dart';

/// Configured HTTP client with explicit timeouts, bounded retries for transient
/// idempotent GET failures, and conversion of [DioException] to [Failure].
final class DioClient {
  DioClient({required this._connectivity, Dio? dio})
    : _dio =
          dio ??
          Dio(
            BaseOptions(
              connectTimeout: AppConstants.networkConnectTimeout,
              receiveTimeout: AppConstants.networkReceiveTimeout,
              sendTimeout: AppConstants.networkConnectTimeout,
              headers: const <String, String>{'Accept': 'application/json'},
            ),
          ) {
    _dio.interceptors.add(_RetryInterceptor(_dio));
  }

  final Connectivity _connectivity;
  final Dio _dio;

  Dio get raw => _dio;

  Future<bool> hasNetworkConnection() async {
    final results = await _connectivity.checkConnectivity();
    return results.any((result) => result != ConnectivityResult.none);
  }

  /// Maps any [DioException] into a localized domain [Failure].
  static Failure mapDioError(DioException error) {
    switch (error.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.transformTimeout:
        return const NetworkFailure.timeout();
      case DioExceptionType.connectionError:
        return const NetworkFailure.noConnection();
      case DioExceptionType.badResponse:
        return NetworkFailure.server(
          statusCode: error.response?.statusCode,
          cause: error,
        );
      case DioExceptionType.cancel:
        return const NetworkFailure(
          code: 'network_cancelled',
          message: 'تم إلغاء الطلب قبل اكتماله.',
        );
      case DioExceptionType.badCertificate:
        return const NetworkFailure(
          code: 'network_bad_certificate',
          message: 'تعذّر التحقق من أمان الاتصال بالخادم.',
        );
      case DioExceptionType.unknown:
        return NetworkFailure.server(cause: error);
    }
  }
}

final class _RetryInterceptor extends Interceptor {
  _RetryInterceptor(this._dio);

  final Dio _dio;
  static const _retryCountKey = 'wird_retry_count';

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final request = err.requestOptions;
    final isGet = request.method.toUpperCase() == 'GET';
    final statusCode = err.response?.statusCode;
    final isRetryableStatus =
        statusCode == null || statusCode >= 500 || statusCode == 429;
    final isTransientType =
        err.type == DioExceptionType.connectionTimeout ||
        err.type == DioExceptionType.receiveTimeout ||
        err.type == DioExceptionType.badResponse && isRetryableStatus;

    final currentAttempt = (request.extra[_retryCountKey] as int?) ?? 0;

    if (isGet &&
        isTransientType &&
        currentAttempt < AppConstants.maxGetRetries) {
      final nextAttempt = currentAttempt + 1;
      request.extra[_retryCountKey] = nextAttempt;
      await Future<void>.delayed(Duration(milliseconds: 400 * nextAttempt));
      try {
        final response = await _dio.fetch<dynamic>(request);
        handler.resolve(response);
        return;
      } on DioException catch (retryError) {
        handler.next(retryError);
        return;
      }
    }

    handler.next(err);
  }
}
