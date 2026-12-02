import 'package:dio/dio.dart';

import '../../app/config/app_config.dart';
import '../storage/secure_storage_service.dart';

class DioClient {
  DioClient({Dio? dio, required SecureStorageService secureStorage})
      : dio = dio ??
            Dio(BaseOptions(
              baseUrl: '${AppConfig.apiBaseUrl.replaceFirst(RegExp(r'/+$'), '')}/',
              connectTimeout: const Duration(seconds: 15),
              receiveTimeout: const Duration(seconds: 20),
              headers: const {'Accept': 'application/json'},
            )),
        _secureStorage = secureStorage {
    this.dio.interceptors.add(InterceptorsWrapper(
      onRequest: (options, handler) async {
        final token = await _secureStorage.readAccessToken();
        if (token != null && token.isNotEmpty) {
          options.headers['Authorization'] = 'Bearer $token';
        }
        handler.next(options);
      },
      onError: (error, handler) async {
        final options = error.requestOptions;
        if (error.response?.statusCode != 401 ||
            options.extra['authRetry'] == true) {
          handler.next(error);
          return;
        }

        try {
          final accessToken = await _refreshAccessToken();
          if (accessToken == null) {
            handler.next(error);
            return;
          }

          options
            ..headers['Authorization'] = 'Bearer $accessToken'
            ..extra['authRetry'] = true;
          final retriedResponse = await this.dio.fetch<dynamic>(options);
          handler.resolve(retriedResponse);
        } on DioException catch (retryError) {
          if (retryError.response?.statusCode == 401) {
            await _secureStorage.clearTokens();
          }
          handler.next(retryError);
        } catch (_) {
          handler.next(error);
        }
      },
    ));
  }

  final Dio dio;
  final SecureStorageService _secureStorage;
  Future<String?>? _refreshInProgress;

  Future<String?> _refreshAccessToken() {
    final pending = _refreshInProgress;
    if (pending != null) return pending;

    final refresh = _requestRefreshedAccessToken();
    _refreshInProgress = refresh;
    return refresh.whenComplete(() {
      if (identical(_refreshInProgress, refresh)) {
        _refreshInProgress = null;
      }
    });
  }

  Future<String?> _requestRefreshedAccessToken() async {
    final refreshToken = await _secureStorage.readRefreshToken();
    if (refreshToken == null || refreshToken.isEmpty) return null;

    try {
      // Keep refresh isolated from the expired bearer token and the 401 retry interceptor.
      final refreshClient = Dio(BaseOptions(
        baseUrl: dio.options.baseUrl,
        connectTimeout: dio.options.connectTimeout,
        receiveTimeout: dio.options.receiveTimeout,
        headers: const {'Accept': 'application/json'},
      ));
      final response = await refreshClient.post<dynamic>(
        'auth/token/refresh/',
        data: {'refresh': refreshToken},
      );
      final body = response.data;
      final envelope = body is Map ? body : const <String, dynamic>{};
      final payload = envelope['data'] is Map ? envelope['data'] as Map : envelope;
      final accessToken = payload['access']?.toString();
      if (accessToken == null || accessToken.isEmpty) return null;

      final nextRefreshToken = payload['refresh']?.toString();
      await _secureStorage.saveTokens(
        access: accessToken,
        refresh: nextRefreshToken == null || nextRefreshToken.isEmpty
            ? refreshToken
            : nextRefreshToken,
      );
      return accessToken;
    } on DioException catch (error) {
      // Preserve credentials during transient network/server failures so a later
      // request can refresh again. Clear them only when the refresh token is rejected.
      if (error.response?.statusCode == 400 || error.response?.statusCode == 401) {
        await _secureStorage.clearTokens();
      }
      return null;
    }
  }
}
