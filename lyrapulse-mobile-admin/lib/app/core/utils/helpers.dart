import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../theme/app_colors.dart';

/// Paginated ({results:[]}) / wrapped ({data:[]}) / plain list - ellathaiyum handle pannum.
List<Map<String, dynamic>> extractList(dynamic d) {
  dynamic list = d;
  if (d is Map) list = d['results'] ?? d['data'] ?? d['items'] ?? [];
  if (list is Map) list = list['results'] ?? [];
  if (list is! List) return [];
  return list
      .whereType<Map>()
      .map((e) => Map<String, dynamic>.from(e))
      .toList();
}

/// Backend field name maarina inga mattum change pannina podhum.
dynamic pick(Map<String, dynamic> m, List<String> keys, [dynamic def]) {
  for (final k in keys) {
    if (m[k] != null && '${m[k]}'.isNotEmpty) return m[k];
  }
  return def;
}

/// Value Map-a irundha (designation: {id, name}) adhula irundhu name edukkum.
String textOf(dynamic v) {
  if (v == null) return '';
  if (v is Map) {
    return '${pick(Map<String, dynamic>.from(v), ['name', 'title', 'label', 'code'], '')}';
  }
  return '$v';
}

String personName(Map<String, dynamic> e) {
  final emp = e['employee'];
  if (emp is Map) {
    final m = Map<String, dynamic>.from(emp);
    final n = pick(m, ['name', 'full_name', 'employee_name']);
    if (n != null) return '$n';
    final f = m['first_name'];
    if (f != null) return '$f ${m['last_name'] ?? ''}'.trim();
  }
  final n = pick(e, ['employee_name', 'name', 'full_name']);
  if (n != null) return '$n';
  final f = e['first_name'];
  if (f != null) return '$f ${e['last_name'] ?? ''}'.trim();
  return '-';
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
  return e.toString().replaceFirst('Exception: ', '');
}

void showError(Object e) => Get.snackbar('Error', errorMessage(e),
    snackPosition: SnackPosition.BOTTOM,
    backgroundColor: AppColors.error,
    colorText: AppColors.surface,
    margin: const EdgeInsets.all(12),
    borderRadius: 12);

void showSuccess(String m) => Get.snackbar('Success', m,
    snackPosition: SnackPosition.BOTTOM,
    backgroundColor: AppColors.success,
    colorText: AppColors.surface,
    margin: const EdgeInsets.all(12),
    borderRadius: 12);
