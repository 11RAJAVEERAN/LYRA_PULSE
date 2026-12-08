import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// Paginated ({results:[]}) / wrapped ({data:[]}) / plain list - ellathaiyum handle pannum.
List<Map<String, dynamic>> extractList(dynamic d) {
  dynamic list = d;
  if (d is Map) list = d['results'] ?? d['data'] ?? d['items'] ?? [];
  if (list is Map) list = list['results'] ?? [];
  return (list as List).map((e) => Map<String, dynamic>.from(e)).toList();
}

/// Backend field name maarina inga mattum change pannina podhum.
dynamic pick(Map<String, dynamic> m, List<String> keys, [dynamic def]) {
  for (final k in keys) {
    if (m[k] != null) return m[k];
  }
  return def;
}

String errorMessage(Object e) {
  if (e is DioException) {
    final d = e.response?.data;
    if (d is Map && d.isNotEmpty) {
  final errs = d['errors'];
  if (errs is Map && errs.isNotEmpty) {
    final first = errs.values.first;
    return first is List ? first.join(', ') : first.toString();
  }
  final v = d['detail'] ?? d['message'] ?? d['error'] ?? d.values.first;
  return v.toString();
}
    if (e.type == DioExceptionType.connectionTimeout ||
        e.type == DioExceptionType.connectionError) {
      return 'Network problem. Check your internet.';
    }
    return e.message ?? 'Something went wrong';
  }
  return e.toString();
}

void showError(Object e) => Get.snackbar('Error', errorMessage(e),
    snackPosition: SnackPosition.BOTTOM,
    backgroundColor: Colors.red.shade600,
    colorText: Colors.white,
    margin: const EdgeInsets.all(12));

void showSuccess(String m) => Get.snackbar('Success', m,
    snackPosition: SnackPosition.BOTTOM,
    backgroundColor: Colors.green.shade600,
    colorText: Colors.white,
    margin: const EdgeInsets.all(12));
