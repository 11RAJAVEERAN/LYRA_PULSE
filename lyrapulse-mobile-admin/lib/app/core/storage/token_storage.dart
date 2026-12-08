import 'package:get_storage/get_storage.dart';

class TokenStorage {
  final _box = GetStorage();
  static const _a = 'access', _r = 'refresh';

  String? get access => _box.read<String>(_a);
  String? get refresh => _box.read<String>(_r);
  bool get hasToken => access != null && access!.isNotEmpty;

  Future<void> save(String access, String? refresh) async {
    await _box.write(_a, access);
    if (refresh != null) await _box.write(_r, refresh);
  }

  Future<void> clear() async {
    await _box.remove(_a);
    await _box.remove(_r);
  }
}
