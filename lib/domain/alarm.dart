import 'dart:convert';

const kSchemaVersion = 1;
const kMaxAlarms = 30;

enum TaskType { none, tapEcho }

class Sound {
  const Sound(this.id, this.pro);
  final String id;
  final bool pro;
}

const kSounds = <Sound>[
  Sound('soft_bell', false),
  Sound('morning_chime', false),
  Sound('low_pad', false),
  Sound('birdsong_air', true),
  Sound('music_box', true),
  Sound('warm_harp', true),
  Sound('wind_chimes', true),
  Sound('slow_marimba', true),
];

Sound soundById(String id) => kSounds.firstWhere((s) => s.id == id, orElse: () => kSounds.first);

const kRampLengths = [30, 60, 90, 120]; // 120 is Pro
const kSnoozeChoices = [5, 9, 10];
const kPreAlarmChoices = [10, 20, 30];

class Alarm {
  Alarm({
    required this.id,
    this.label = '',
    this.hour = 7,
    this.minute = 0,
    List<int>? days,
    this.enabled = true,
    this.soundId = 'soft_bell',
    this.rampStartPct = 20,
    this.rampSecs = 60,
    this.vibrateRamp = true,
    this.preAlarmMin,
    this.task = TaskType.tapEcho,
    this.taskNotes = 3,
    this.snoozeMin = 9,
    this.snoozeMax = 3,
    this.skipNext = false,
  }) : days = days ?? <int>[]; // ISO weekdays 1=Mon..7=Sun; empty = one-off

  final String id;
  String label;
  int hour, minute;
  List<int> days;
  bool enabled;
  String soundId;
  int rampStartPct, rampSecs;
  bool vibrateRamp;
  int? preAlarmMin;
  TaskType task;
  int taskNotes, snoozeMin, snoozeMax;
  bool skipNext;

  bool get repeats => days.isNotEmpty;

  Alarm copy() => Alarm.fromJson(toJson())!;

  Map<String, dynamic> toJson() => {
        'v': kSchemaVersion,
        'id': id,
        'label': label,
        'hour': hour,
        'minute': minute,
        'days': days,
        'enabled': enabled,
        'soundId': soundId,
        'rampStartPct': rampStartPct,
        'rampSecs': rampSecs,
        'vibrateRamp': vibrateRamp,
        if (preAlarmMin != null) 'preAlarmMin': preAlarmMin,
        'task': {'type': task.name, 'notes': taskNotes},
        'snoozeMin': snoozeMin,
        'snoozeMax': snoozeMax,
        'skipNext': skipNext,
      };

  /// Strict schema validation: returns null for anything malformed (never throws).
  static Alarm? fromJson(Object? j) {
    if (j is! Map) return null;
    try {
      final id = j['id'];
      final hour = j['hour'], minute = j['minute'];
      if (id is! String || id.isEmpty || hour is! int || minute is! int) return null;
      if (hour < 0 || hour > 23 || minute < 0 || minute > 59) return null;
      final days = [for (final d in (j['days'] as List? ?? const [])) d as int];
      if (days.any((d) => d < 1 || d > 7)) return null;
      final t = (j['task'] as Map?) ?? const {};
      final type = TaskType.values.firstWhere((e) => e.name == t['type'], orElse: () => TaskType.tapEcho);
      return Alarm(
        id: id,
        label: (j['label'] as String?) ?? '',
        hour: hour,
        minute: minute,
        days: days.toSet().toList()..sort(),
        enabled: (j['enabled'] as bool?) ?? true,
        soundId: soundById((j['soundId'] as String?) ?? '').id,
        rampStartPct: ((j['rampStartPct'] as int?) ?? 20).clamp(10, 40),
        rampSecs: ((j['rampSecs'] as int?) ?? 60).clamp(30, 120),
        vibrateRamp: (j['vibrateRamp'] as bool?) ?? true,
        preAlarmMin: j['preAlarmMin'] as int?,
        task: type,
        taskNotes: ((t['notes'] as int?) ?? 3).clamp(3, 5),
        snoozeMin: ((j['snoozeMin'] as int?) ?? 9).clamp(1, 30),
        snoozeMax: ((j['snoozeMax'] as int?) ?? 3).clamp(0, 5),
        skipNext: (j['skipNext'] as bool?) ?? false,
      );
    } catch (_) {
      return null;
    }
  }
}

String encodeAlarms(List<Alarm> l) => jsonEncode({'v': kSchemaVersion, 'alarms': [for (final a in l) a.toJson()]});

List<Alarm> decodeAlarms(String? text) {
  if (text == null || text.isEmpty) return [];
  try {
    final m = jsonDecode(text);
    final list = m is Map ? m['alarms'] : null;
    if (list is! List) return [];
    return [for (final e in list) ?Alarm.fromJson(e)].take(kMaxAlarms).toList();
  } catch (_) {
    return [];
  }
}
