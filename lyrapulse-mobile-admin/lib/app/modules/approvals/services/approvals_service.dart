import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/api_endpoints.dart';
import '../models/approval_item_model.dart';

class ApprovalsException implements Exception {
  final String message;
  ApprovalsException(this.message);
  @override
  String toString() => message;
}

class _ApprovalPage {
  const _ApprovalPage(this.count, this.page, this.pageSize, this.items);

  final int count;
  final int page;
  final int pageSize;
  final List<ApprovalItem> items;
}

class ApprovalsService {
  ApprovalsService(this._dio);
  final Dio _dio;

  static const _pageSize = 100;
  static const _sensitiveLogKey =
      r'(^id$|employee|reason|review_note|note|token|authorization|password|email|phone)';

  String _message(DioException error) {
    switch (error.response?.statusCode) {
      case 401:
        return 'Your session has expired. Please sign in again.';
      case 403:
        return 'Your admin account does not have permission to access leave approvals.';
    }

    final body = error.response?.data;
    if (body is Map) {
      final message = body['message'] ?? body['detail'];
      if (message is String && message.isNotEmpty) return message;
    }
    if (error.type == DioExceptionType.connectionError ||
        error.type == DioExceptionType.connectionTimeout ||
        error.type == DioExceptionType.receiveTimeout) {
      return 'Could not connect to the server. Check your connection and try again.';
    }
    return 'Could not load leave approvals. Please try again.';
  }

  Uri _requestUri(String path, Map<String, dynamic> query) {
    final uri = Uri.parse(_dio.options.baseUrl).resolve(path);
    if (query.isEmpty) return uri;
    return uri.replace(
      queryParameters: query.map((key, value) => MapEntry(key, '$value')),
    );
  }

  dynamic _redactForLog(dynamic value, [String? key]) {
    if (key != null &&
        RegExp(_sensitiveLogKey, caseSensitive: false).hasMatch(key)) {
      return '<redacted>';
    }
    if (value is Map) {
      return value.map(
        (entryKey, entryValue) => MapEntry(
          entryKey.toString(),
          _redactForLog(entryValue, entryKey.toString()),
        ),
      );
    }
    if (value is List) {
      return value.map((item) => _redactForLog(item)).toList();
    }
    if (value is String && key == null) return '<text body omitted>';
    return value;
  }

  String _safeBodyForLog(dynamic body) {
    final encoded = jsonEncode(_redactForLog(body));
    return encoded.length > 1500 ? '${encoded.substring(0, 1500)}…' : encoded;
  }

  void _logRequest(String method, Uri uri) {
    if (kDebugMode) debugPrint('[APPROVALS] request method=$method url=$uri');
  }

  void _logResponse(Response<dynamic> response) {
    if (!kDebugMode) return;
    debugPrint('[APPROVALS] response method=${response.requestOptions.method} '
        'url=${response.requestOptions.uri} status=${response.statusCode}');
    debugPrint('[APPROVALS] response_body=${_safeBodyForLog(response.data)}');
  }

  void _logDioError(DioException error) {
    if (!kDebugMode) return;
    final response = error.response;
    debugPrint('[APPROVALS] error method=${error.requestOptions.method} '
        'url=${error.requestOptions.uri} status=${response?.statusCode} '
        'type=${error.type}');
    if (response != null) {
      debugPrint('[APPROVALS] error_body=${_safeBodyForLog(response.data)}');
    } else {
      debugPrint(
          '[APPROVALS] network_error=${error.message ?? error.type.name}');
    }
    if (response?.statusCode == 401 || response?.statusCode == 403) {
      debugPrint('[APPROVALS] authentication_or_permission_error');
    }
  }

  _ApprovalPage _parsePage(
      dynamic body, int requestedPage, ApprovalStatus status) {
    if (body is! Map) {
      throw const FormatException('Expected an API response object.');
    }
    final envelope = Map<String, dynamic>.from(body);
    if (envelope['success'] != true) {
      throw const FormatException('The API response did not indicate success.');
    }
    final data = envelope['data'];
    if (data is! Map) {
      throw const FormatException('Expected the approvals data object.');
    }
    final pageData = Map<String, dynamic>.from(data);
    final rawResults = pageData['results'];
    if (rawResults is! List) {
      throw const FormatException('Expected the approvals results list.');
    }

    final count = _requiredInt(pageData['count'], 'count');
    final page = _requiredInt(pageData['page'], 'page');
    final pageSize = _requiredInt(pageData['page_size'], 'page_size');
    if (count < 0 ||
        page != requestedPage ||
        pageSize <= 0 ||
        rawResults.length > pageSize) {
      throw const FormatException('The approvals pagination data is invalid.');
    }

    final parsed = <ApprovalItem>[];
    for (final row in rawResults) {
      if (row is! Map) {
        throw const FormatException('An approval result was not an object.');
      }
      final item = ApprovalItem.fromLeaveJson(Map<String, dynamic>.from(row));
      if (item.status != status) {
        throw const FormatException(
            'An approval result did not match the requested status.');
      }
      parsed.add(item);
    }
    return _ApprovalPage(count, page, pageSize, parsed);
  }

  int _requiredInt(dynamic value, String field) {
    final result = value is int ? value : int.tryParse('$value');
    if (result == null) throw FormatException('Invalid $field value.');
    return result;
  }

  Future<List<ApprovalItem>> fetchLeaveApprovals({
    required ApprovalStatus status,
    DateTime? start,
    DateTime? end,
  }) async {
    final dateFormat = DateFormat('yyyy-MM-dd');
    final items = <ApprovalItem>[];
    var page = 1;
    var expectedCount = 0;
    while (true) {
      final query = <String, dynamic>{
        'status': status.apiValue,
        'page': page,
        'page_size': _pageSize,
        if (start != null) 'applied_from': dateFormat.format(start),
        if (end != null) 'applied_to': dateFormat.format(end),
      };
      _logRequest('GET', _requestUri(ApiEndpoints.leaveApprovals, query));
      try {
        final response = await _dio.get(
          ApiEndpoints.leaveApprovals,
          queryParameters: query,
        );
        _logResponse(response);
        final result = _parsePage(response.data, page, status);
        expectedCount = result.count;
        items.addAll(result.items);
        if (items.length >= expectedCount) return items;
        if (result.items.isEmpty) {
          throw const FormatException(
              'The approvals page ended before all results were returned.');
        }
        page++;
      } on DioException catch (error) {
        _logDioError(error);
        throw ApprovalsException(_message(error));
      } on FormatException catch (error) {
        if (kDebugMode) {
          debugPrint('[APPROVALS] parsing_error=${error.message}');
        }
        throw ApprovalsException(
          'The leave approvals response was not in the expected format. Please contact support.',
        );
      }
    }
  }

  Future<void> approveLeave(int id) async {
    await _postAction(ApiEndpoints.approveLeave(id));
  }

  Future<void> rejectLeave(int id, String reason) async {
    await _postAction(ApiEndpoints.rejectLeave(id), data: {'note': reason});
  }

  Future<void> _postAction(String path, {Map<String, dynamic>? data}) async {
    _logRequest('POST', _requestUri(path, const {}));
    try {
      final response = await _dio.post(path, data: data);
      _logResponse(response);
    } on DioException catch (error) {
      _logDioError(error);
      throw ApprovalsException(_message(error));
    }
  }
}
