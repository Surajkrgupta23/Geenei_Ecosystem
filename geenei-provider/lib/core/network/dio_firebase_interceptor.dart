import 'dart:async';
import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:firebase_performance/firebase_performance.dart';
import '../services/firebase_service.dart';
import '../services/remote_config_service.dart';

/// Tracks HTTP latency, status codes, payload sizes via Firebase Performance
/// and captures API/server errors cleanly in Crashlytics & Analytics.
class DioFirebaseInterceptor extends Interceptor {
  static const String _metricKey = '_firebase_perf_metric';
  static const String _actionKey = '_firebase_api_action';
  static const String _startMsKey = '_firebase_start_ms';

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    final action = options.queryParameters['action']?.toString() ?? 'root';
    options.extra[_actionKey] = action;
    options.extra[_startMsKey] = DateTime.now().millisecondsSinceEpoch;

    if (RemoteConfigService.enablePerformanceMonitoring) {
      try {
        final method = _mapHttpMethod(options.method);
        final metric = FirebasePerformance.instance.newHttpMetric(
          options.uri.toString(),
          method,
        );
        metric.putAttribute('api_action', _clipAttr(action));
        if (options.data != null) {
          metric.requestPayloadSize = _estimateSize(options.data);
        }
        await metric.start();
        options.extra[_metricKey] = metric;
      } catch (_) {}
    }

    handler.next(options);
  }

  @override
  Future<void> onResponse(
    Response response,
    ResponseInterceptorHandler handler,
  ) async {
    final action = response.requestOptions.extra[_actionKey]?.toString() ?? 'root';
    final metric = response.requestOptions.extra[_metricKey] as HttpMetric?;
    final statusCode = response.statusCode ?? 0;

    bool apiSuccess = statusCode >= 200 && statusCode < 400;
    String? apiErrorMsg;

    final body = response.data;
    if (body is Map && body['success'] == false) {
      apiSuccess = false;
      apiErrorMsg = body['message']?.toString();
    } else if (statusCode >= 400) {
      apiErrorMsg = 'HTTP $statusCode';
    }

    if (metric != null) {
      try {
        metric.httpResponseCode = statusCode;
        metric.responseContentType =
            response.headers.value(Headers.contentTypeHeader);
        metric.responsePayloadSize = _estimateSize(response.data);
        metric.putAttribute('api_success', apiSuccess ? 'true' : 'false');
        await metric.stop();
      } catch (_) {}
    }

    // Track server 5xx / unexpected API errors (skip normal user input validation noise).
    if (statusCode >= 500 || (statusCode >= 200 && body is String && body.contains('<html'))) {
      unawaited(
        AppFirebaseService.recordNonFatalError(
          Exception('API Error ($action): HTTP $statusCode'),
          StackTrace.current,
          reason: 'api_server_error_$action',
          context: {
            'api_action': action,
            'status_code': statusCode,
            'api_message': ?apiErrorMsg,
          },
        ),
      );
      unawaited(
        AppFirebaseService.logEvent('api_error', parameters: {
          'api_action': action,
          'status_code': statusCode,
        }),
      );
    }

    handler.next(response);
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final action = err.requestOptions.extra[_actionKey]?.toString() ?? 'root';
    final metric = err.requestOptions.extra[_metricKey] as HttpMetric?;
    final startMs = err.requestOptions.extra[_startMsKey] as int?;
    final elapsedMs = startMs != null
        ? (DateTime.now().millisecondsSinceEpoch - startMs)
        : 0;
    final statusCode = err.response?.statusCode;

    if (metric != null) {
      try {
        if (statusCode != null) {
          metric.httpResponseCode = statusCode;
        }
        metric.putAttribute('api_success', 'false');
        metric.putAttribute('error_type', err.type.name);
        await metric.stop();
      } catch (_) {}
    }

    unawaited(
      AppFirebaseService.recordNonFatalError(
        err,
        err.stackTrace,
        reason: 'dio_${err.type.name}_$action',
        context: {
          'api_action': action,
          'dio_type': err.type.name,
          'elapsed_ms': elapsedMs,
          'status_code': ?statusCode,
        },
      ),
    );
    unawaited(
      AppFirebaseService.logEvent('api_error', parameters: {
        'api_action': action,
        'error_type': err.type.name,
        'status_code': statusCode ?? 0,
        'elapsed_ms': elapsedMs,
      }),
    );

    handler.next(err);
  }

  static HttpMethod _mapHttpMethod(String method) {
    switch (method.toUpperCase()) {
      case 'POST':
        return HttpMethod.Post;
      case 'PUT':
        return HttpMethod.Put;
      case 'DELETE':
        return HttpMethod.Delete;
      case 'PATCH':
        return HttpMethod.Patch;
      case 'HEAD':
        return HttpMethod.Head;
      case 'OPTIONS':
        return HttpMethod.Options;
      default:
        return HttpMethod.Get;
    }
  }

  static String _clipAttr(String raw) {
    final trimmed = raw.trim();
    return trimmed.length > 100 ? trimmed.substring(0, 100) : trimmed;
  }

  static int _estimateSize(dynamic data) {
    try {
      if (data == null) return 0;
      if (data is List<int>) return data.length;
      if (data is String) return utf8.encode(data).length;
      if (data is Map || data is List) return utf8.encode(jsonEncode(data)).length;
      return data.toString().length;
    } catch (_) {
      return 0;
    }
  }
}
