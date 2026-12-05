import 'package:app_core/app_core.dart';

import '../domain/alarm.dart';

class AlarmRepo {
  AlarmRepo(this.storage) {
    _list = decodeAlarms(storage.getString(_key));
  }
  static const _key = 'hb.alarms';
  final Storage storage;
  late List<Alarm> _list;

  List<Alarm> get all => List.unmodifiable(_list);
  bool get full => _list.length >= kMaxAlarms;

  Future<bool> upsert(Alarm a) async {
    final i = _list.indexWhere((e) => e.id == a.id);
    if (i < 0) {
      if (full) return false;
      _list.add(a);
    } else {
      _list[i] = a;
    }
    await _save();
    return true;
  }

  Future<void> delete(String id) async {
    _list.removeWhere((e) => e.id == id);
    await _save();
  }

  Future<void> _save() => storage.setString(_key, encodeAlarms(_list));
}
