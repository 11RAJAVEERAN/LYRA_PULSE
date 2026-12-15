import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart' hide Response;

import '../constants/api_endpoints.dart';
import '../storage/token_storage.dart';
import '../../routes/app_routes.dart';

class ApiClient {
  final TokenStorage tokens;
  late final Dio dio;
  final Dio _plain = Dio(BaseOptions(baseUrl: ApiEndpoints.baseUrl));
  bool _refreshing = false;

  ApiClient(this.tokens) {
    dio = Dio(BaseOptions(
      baseUrl: ApiEndpoints.baseUrl,
      connectTimeout: const Duration(seconds: 20),
      receiveTimeout: const Duration(seconds: 30),
      headers: {'Accept': 'application/json'},
    ));

    if (kDebugMode) {
      dio.interceptors.add(LogInterceptor(
        requestHeader: false,
        requestBody: false,
        responseHeader: false,
        responseBody: false,
      ));
    }

    dio.interceptors.add(InterceptorsWrapper(
      onRequest: (o, h) {
        final t = tokens.access;
        if (t != null) o.headers['Authorization'] = 'Bearer $t';
        h.next(o);
      },
      onError: (e, h) async {
        final p = e.requestOptions.path;
        final isLoginCall = p.contains('send-otp') ||
            p.contains('verify-otp') ||
            p.contains('token/refresh');
        if (e.response?.statusCode == 401 &&
            !isLoginCall &&
            !_refreshing &&
            tokens.refresh != null) {
          _refreshing = true;
          try {
            final r = await _plain.post(ApiEndpoints.tokenRefresh,
                data: {'refresh': tokens.refresh});
            final raw = r.data;
            final m = (raw is Map && raw['data'] is Map) ? raw['data'] : raw;
            await tokens.save(m['access'], m['refresh']);
            final req = e.requestOptions;
            req.headers['Authorization'] = 'Bearer ${tokens.access}';
            _refreshing = false;
            return h.resolve(await dio.fetch(req));
          } catch (_) {
            _refreshing = false;
            await tokens.clear();
            Get.offAllNamed(Routes.login);
          }
        }
        h.next(e);
      },
    ));
  }

  Future<dynamic> get(String path, {Map<String, dynamic>? query}) async =>
      (await dio.get(path, queryParameters: query)).data;

  Future<dynamic> post(String path, {dynamic data}) async =>
      (await dio.post(path, data: data)).data;

  Future<dynamic> patch(String path, {dynamic data}) async =>
      (await dio.patch(path, data: data)).data;

  Future<dynamic> delete(String path) async => (await dio.delete(path)).data;
}
