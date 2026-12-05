import 'alarm.dart';

/// All domain times are "wall-clock": a UTC-flagged DateTime whose fields are the local clock reading.
/// This keeps the maths free of DST; the scheduler maps wall time to real instants (see scheduler.dart).
DateTime wall(int y, int mo, int d, [int h = 0, int mi = 0]) => DateTime.utc(y, mo, d, h, mi);
DateTime wallFromLocal(DateTime t) => wall(t.year, t.month, t.day, t.hour, t.minute, );

/// Next ring strictly after [now], or null when disabled / one-off already past.
/// [skipNext] drops the first match (repeating alarms), then the following one is returned.
DateTime? nextRing(Alarm a, DateTime now) {
  if (!a.enabled) return null;
  final matches = ringsAfter(a, now, a.skipNext && a.repeats ? 2 : 1);
  if (matches.isEmpty) return null;
  return matches.last;
}

/// Up to [count] rings strictly after [now] (ignores skipNext).
List<DateTime> ringsAfter(Alarm a, DateTime now, int count) {
  final out = <DateTime>[];
  final day0 = wall(now.year, now.month, now.day);
  for (var i = 0; i < 400 && out.length < count; i++) {
    final d = day0.add(Duration(days: i));
    if (a.repeats && !a.days.contains(d.weekday)) continue;
    final t = wall(d.year, d.month, d.day, a.hour, a.minute);
    if (t.isAfter(now)) out.add(t);
    if (!a.repeats && out.isNotEmpty) break;
  }
  return out;
}

/// Rings the scheduler should plan: respects skipNext.
List<DateTime> plannedRings(Alarm a, DateTime now, int count) {
  if (!a.enabled) return [];
  final all = ringsAfter(a, now, count + 1);
  return a.skipNext && a.repeats && all.isNotEmpty ? all.sublist(1) : all.take(count).toList();
}

DateTime preAlarmTime(Alarm a, DateTime ring) =>
    ring.subtract(Duration(minutes: a.preAlarmMin ?? 0));

/// Next pre-alarm nudge still in the future, or null.
DateTime? nextPreAlarm(Alarm a, DateTime now) {
  if (a.preAlarmMin == null || !a.enabled) return null;
  for (final r in plannedRings(a, now, 3)) {
    final p = preAlarmTime(a, r);
    if (p.isAfter(now)) return p;
  }
  return null;
}

/// "7 h 20 m" style countdown parts (hours, minutes, rounded up to the next minute).
(int, int) untilParts(DateTime now, DateTime ring) {
  var m = ring.difference(now).inSeconds;
  m = (m + 59) ~/ 60;
  return (m ~/ 60, m % 60);
}
