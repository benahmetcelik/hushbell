import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hushbell/data/alarm_repo.dart';
import 'package:hushbell/domain/alarm.dart';
import 'package:hushbell/domain/next_ring.dart';
import 'package:hushbell/domain/ramp.dart';
import 'package:hushbell/domain/tap_echo.dart';
import 'package:hushbell/services/scheduler.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'helpers.dart';

DateTime w(int y, int mo, int d, [int h = 0, int mi = 0]) => wall(y, mo, d, h, mi);
String f(DateTime? t) => t == null ? 'null' : '${t.year}-${t.month.toString().padLeft(2, '0')}-${t.day.toString().padLeft(2, '0')} ${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

class Fx {
  Fx(this.name, this.alarm, this.now, this.expected);
  final String name;
  final Alarm alarm;
  final DateTime now;
  final DateTime? expected;
}

Alarm al({int h = 7, int m = 0, List<int> days = const [], bool skip = false, bool on = true}) =>
    Alarm(id: 'x', hour: h, minute: m, days: [...days], skipNext: skip, enabled: on);

void main() {
  ringChannelTests();
  // 2026-12-05 is a Saturday.
  final fixtures = <Fx>[
    Fx('one-off later today', al(h: 8), w(2026, 12, 5, 6), w(2026, 12, 5, 8)),
    Fx('one-off already passed -> tomorrow', al(h: 5), w(2026, 12, 5, 6), w(2026, 12, 6, 5)),
    Fx('one-off exactly now -> tomorrow', al(h: 6), w(2026, 12, 5, 6), w(2026, 12, 6, 6)),
    Fx('one-off one minute ahead', al(h: 6, m: 1), w(2026, 12, 5, 6), w(2026, 12, 5, 6, 1)),
    Fx('weekdays from Saturday -> Monday', al(days: [1, 2, 3, 4, 5]), w(2026, 12, 5, 6), w(2026, 12, 7, 7)),
    Fx('weekdays Friday after time -> Monday', al(days: [1, 2, 3, 4, 5]), w(2026, 12, 4, 8), w(2026, 12, 7, 7)),
    Fx('weekdays Friday before time -> today', al(days: [1, 2, 3, 4, 5]), w(2026, 12, 4, 6), w(2026, 12, 4, 7)),
    Fx('weekend only from Wednesday', al(days: [6, 7]), w(2026, 12, 2, 12), w(2026, 12, 5, 7)),
    Fx('single day Sunday from Sunday after time', al(days: [7]), w(2026, 12, 6, 9), w(2026, 12, 13, 7)),
    Fx('every day after time', al(days: [1, 2, 3, 4, 5, 6, 7]), w(2026, 12, 5, 9), w(2026, 12, 6, 7)),
    Fx('month rollover (Dec 31 -> Jan 1)', al(), w(2026, 12, 31, 8), w(2027, 1, 1, 7)),
    Fx('year rollover weekly Friday', al(days: [5]), w(2026, 12, 31, 8), w(2027, 1, 1, 7)),
    Fx('leap day exists (2028-02-28 -> 29)', al(), w(2028, 2, 28, 8), w(2028, 2, 29, 7)),
    Fx('non-leap year skips Feb 29 (2027)', al(), w(2027, 2, 28, 8), w(2027, 3, 1, 7)),
    Fx('leap day weekday alarm (Tue 2028-02-29)', al(days: [2]), w(2028, 2, 25, 12), w(2028, 2, 29, 7)),
    Fx('midnight alarm 00:00 from 23:59', al(h: 0), w(2026, 12, 5, 23, 59), w(2026, 12, 6, 0)),
    Fx('23:59 alarm from 00:00', al(h: 23, m: 59), w(2026, 12, 5, 0), w(2026, 12, 5, 23, 59)),
    Fx('disabled alarm never rings', al(on: false), w(2026, 12, 5, 6), null),
    Fx('skipNext weekdays from Saturday -> Tuesday', al(days: [1, 2, 3, 4, 5], skip: true), w(2026, 12, 5, 6), w(2026, 12, 8, 7)),
    Fx('skipNext daily -> tomorrow (today skipped)', al(days: [1, 2, 3, 4, 5, 6, 7], skip: true), w(2026, 12, 5, 6), w(2026, 12, 6, 7)),
    Fx('skipNext single weekday -> following week', al(days: [1], skip: true), w(2026, 12, 5, 6), w(2026, 12, 14, 7)),
    Fx('DST spring US wall time is kept (Mar 8 2026 02:30)', al(h: 2, m: 30), w(2026, 3, 8, 1), w(2026, 3, 8, 2, 30)),
    Fx('DST spring EU wall time is kept (Mar 29 2026 02:30)', al(h: 2, m: 30), w(2026, 3, 29, 1), w(2026, 3, 29, 2, 30)),
    Fx('DST fall US wall time is kept (Nov 1 2026 01:30)', al(h: 1, m: 30), w(2026, 11, 1, 0), w(2026, 11, 1, 1, 30)),
    Fx('DST fall EU wall time is kept (Oct 25 2026 02:30)', al(h: 2, m: 30), w(2026, 10, 25, 0), w(2026, 10, 25, 2, 30)),
    Fx('weekday across DST week boundary', al(days: [1], h: 6), w(2026, 3, 7, 12), w(2026, 3, 9, 6)),
    Fx('late-night now, early alarm, weekdays Sunday night', al(days: [1, 2, 3, 4, 5], h: 5, m: 30), w(2026, 12, 6, 23, 30), w(2026, 12, 7, 5, 30)),
    Fx('Mon+Wed+Fri from Wednesday after time', al(days: [1, 3, 5]), w(2026, 12, 9, 8), w(2026, 12, 11, 7)),
    Fx('Mon+Wed+Fri from Wednesday before time', al(days: [1, 3, 5]), w(2026, 12, 9, 6), w(2026, 12, 9, 7)),
    Fx('far future one-off next day', al(h: 7), w(2099, 12, 31, 8), w(2100, 1, 1, 7)),
    Fx('2100 is not a leap year', al(), w(2100, 2, 28, 8), w(2100, 3, 1, 7)),
  ];

  group('nextRing fixtures', () {
    final lines = <String>[];
    for (final fx in fixtures) {
      test(fx.name, () {
        final got = nextRing(fx.alarm, fx.now);
        lines.add('${got == fx.expected || (got != null && fx.expected != null && got.isAtSameMomentAs(fx.expected!)) ? 'PASS' : 'FAIL'}  ${fx.name}: now=${f(fx.now)} -> ${f(got)} (expected ${f(fx.expected)})');
        expect(got, fx.expected);
      });
    }
    tearDownAll(() => File('Store/qa/nextring_fixtures.txt').writeAsStringSync('${lines.join('\n')}\n${fixtures.length} fixtures\n'));
  });

  group('pre-alarm', () {
    test('20 min before, crossing midnight', () {
      final a = al(h: 0, m: 10)..preAlarmMin = 20;
      final r = nextRing(a, w(2026, 12, 5, 22))!;
      expect(f(r), '2026-12-06 00:10');
      expect(f(preAlarmTime(a, r)), '2026-12-05 23:50');
      expect(f(nextPreAlarm(a, w(2026, 12, 5, 22))), '2026-12-05 23:50');
    });
    test('pre-alarm already past: one-off has none, daily nudges for tomorrow', () {
      final once = al(h: 7)..preAlarmMin = 20;
      expect(nextPreAlarm(once, w(2026, 12, 5, 6, 50)), isNull);
      final daily = al(h: 7, days: [1, 2, 3, 4, 5, 6, 7])..preAlarmMin = 20;
      expect(f(nextPreAlarm(daily, w(2026, 12, 5, 6, 50))), '2026-12-06 06:40');
    });
    test('no pre-alarm when off', () => expect(nextPreAlarm(al(), w(2026, 12, 5)), isNull));
  });

  group('ramp', () {
    test('monotonic, bounded, 0..1', () {
      for (final start in [10, 20, 40]) {
        for (final secs in kRampLengths) {
          var prev = -1.0;
          for (var t = -5.0; t <= secs + 20; t += 0.5) {
            final v = rampVolume(t, start, secs);
            expect(v, inInclusiveRange(0, 1));
            expect(v, greaterThanOrEqualTo(prev));
            prev = v;
          }
          expect(rampVolume(0, start, secs), closeTo(start / 100, 1e-9));
          expect(rampVolume(secs.toDouble(), start, secs), 1);
        }
      }
    });
    test('ease-in-out midpoint is halfway', () => expect(rampVolume(30, 20, 60), closeTo(0.6, 1e-9)));
    test('vibration tiers grow with volume', () {
      expect(vibrationTier(0.1), 1);
      expect(vibrationTier(0.5), 2);
      expect(vibrationTier(0.95), 3);
    });
  });

  group('tap echo', () {
    test('deterministic per seed', () => expect(generateEcho(42, 4), generateEcho(42, 4)));
    test('no more than 2 identical in a row, 3-5 notes, pads 0..3', () {
      for (var seed = 0; seed < 500; seed++) {
        for (final n in [3, 4, 5]) {
          final s = generateEcho(seed, n);
          expect(s.length, n);
          expect(s.every((p) => p >= 0 && p < 4), isTrue);
          for (var i = 2; i < s.length; i++) {
            expect(s[i] == s[i - 1] && s[i] == s[i - 2], isFalse, reason: 'seed $seed: $s');
          }
        }
      }
    });
    test('correct sequence completes', () {
      final seq = generateEcho(1, 3);
      final e = EchoSession(seq);
      expect(e.tap(seq[0]), EchoResult.progress);
      expect(e.tap(seq[1]), EchoResult.progress);
      expect(e.tap(seq[2]), EchoResult.complete);
    });
    test('wrong tap restarts; fails open after 3 misses', () {
      final seq = generateEcho(1, 3);
      final wrong = (seq[0] + 1) % 4;
      final e = EchoSession(seq);
      expect(e.tap(wrong), EchoResult.wrong);
      expect(e.index, 0);
      expect(e.tap(wrong), EchoResult.wrong);
      expect(e.tap(wrong), EchoResult.failOpen);
      expect(e.failedOpen, isTrue);
      expect(e.tap(seq[0]), EchoResult.failOpen);
    });
  });

  group('alarm model + repo', () {
    test('json round trip', () {
      final a = Alarm(id: 'a1', label: 'Gym', hour: 6, minute: 45, days: [1, 3], preAlarmMin: 20, soundId: 'low_pad', taskNotes: 4);
      final b = Alarm.fromJson(a.toJson())!;
      expect(b.toJson(), a.toJson());
    });
    test('schema validation rejects garbage, never throws', () {
      for (final bad in [null, 1, 'x', {}, {'id': 'a'}, {'id': 'a', 'hour': 25, 'minute': 0}, {'id': 'a', 'hour': 1, 'minute': 60}, {'id': 'a', 'hour': 1, 'minute': 1, 'days': [9]}, {'id': 'a', 'hour': 1, 'minute': 1, 'days': 'x'}]) {
        expect(Alarm.fromJson(bad), isNull);
      }
      expect(decodeAlarms('not json'), isEmpty);
      expect(decodeAlarms('{"alarms": 4}'), isEmpty);
    });
    test('values are clamped to the allowed ranges', () {
      final a = Alarm.fromJson({'id': 'a', 'hour': 1, 'minute': 1, 'rampStartPct': 99, 'rampSecs': 1, 'soundId': 'nope'})!;
      expect(a.rampStartPct, 40);
      expect(a.rampSecs, 30);
      expect(a.soundId, 'soft_bell');
    });
    test('CRUD + 30 alarm cap + persistence', () async {
      final st = await testStorage();
      final r = AlarmRepo(st);
      for (var i = 0; i < kMaxAlarms; i++) {
        expect(await r.upsert(Alarm(id: 'a$i')), isTrue);
      }
      expect(await r.upsert(Alarm(id: 'extra')), isFalse);
      expect(await r.upsert(Alarm(id: 'a0', hour: 9)), isTrue); // edit still allowed
      expect(AlarmRepo(st).all.length, kMaxAlarms);
      expect(AlarmRepo(st).all.first.hour, 9);
      await r.delete('a1');
      expect(AlarmRepo(st).all.length, kMaxAlarms - 1);
    });
  });

  group('scheduler', () {
    String body(Alarm a) => 'b';
    List<PendingRing> plan(AlarmPlanner p, List<Alarm> l, DateTime now, {Map<String, DateTime> snoozes = const {}}) =>
        p.plan(l, snoozes, now, ringTitle: 'r', ringBody: body, preTitle: 'p', preBody: 'pb');

    test('android window: next 7 rings per alarm, sorted, unique ids', () {
      final l = plan(AlarmPlanner(), [al(days: [1, 2, 3, 4, 5, 6, 7])], w(2026, 12, 5, 6));
      expect(l.length, 7);
      expect(l.map((e) => e.at).toList(), [...l.map((e) => e.at)]..sort());
      expect({for (final e in l) e.id}.length, 7);
    });
    test('one-off alarm schedules exactly one ring', () => expect(plan(AlarmPlanner(), [al()], w(2026, 12, 5, 6)).length, 1));
    test('pre-alarm adds a nudge 20 min earlier', () {
      final a = al(days: [1])..preAlarmMin = 20;
      final l = plan(AlarmPlanner(androidRings: 1), [a], w(2026, 12, 5, 6));
      expect(l.map((e) => e.kind), [PendingKind.pre, PendingKind.ring]);
      expect(f(l.first.at), '2026-12-07 06:40');
    });
    test('disabled alarms schedule nothing', () => expect(plan(AlarmPlanner(), [al(on: false)], w(2026, 12, 5, 6)), isEmpty));
    test('skipNext drops the first ring', () {
      final l = plan(AlarmPlanner(androidRings: 1), [al(days: [1, 2, 3, 4, 5], skip: true)], w(2026, 12, 5, 6));
      expect(f(l.single.at), '2026-12-08 07:00');
    });
    test('snooze adds an extra ring', () {
      final l = plan(AlarmPlanner(androidRings: 1), [al()], w(2026, 12, 5, 7, 1), snoozes: {'x': w(2026, 12, 5, 7, 10)});
      expect(l.map((e) => f(e.at)), contains('2026-12-05 07:10'));
    });
    test('iOS: notification chain per ring, window stays under 64 pending', () {
      final p = AlarmPlanner(ios: true);
      final alarms = [for (var i = 0; i < 6; i++) Alarm(id: 'a$i', hour: 6 + i, days: [1, 2, 3, 4, 5, 6, 7])];
      final l = plan(p, alarms, w(2026, 12, 5, 0));
      expect(l.length, lessThanOrEqualTo(60));
      final first = l.where((e) => e.alarmId == 'a0').take(8).toList();
      expect(first.map((e) => e.kind).first, PendingKind.ring);
      expect(first.skip(1).every((e) => e.kind == PendingKind.chain), isTrue);
      expect(first[1].at.difference(first[0].at).inSeconds, 45);
    });
    test('payloads', () {
      final l = plan(AlarmPlanner(androidRings: 1), [al(days: [1])..preAlarmMin = 10], w(2026, 12, 5, 6));
      expect(l.map((e) => e.payload), ['pre:x', 'ring:x']);
    });
  });

  group('DST: wall time -> instant', () {
    setUpAll(tzdata.initializeTimeZones);
    test('US spring-forward 02:30 does not exist -> 03:30', () {
      final i = toInstant(w(2026, 3, 8, 2, 30), tz.getLocation('America/New_York'));
      expect([i.hour, i.minute], [3, 30]);
    });
    test('EU spring-forward 02:30 does not exist -> 03:30', () {
      final i = toInstant(w(2026, 3, 29, 2, 30), tz.getLocation('Europe/Berlin'));
      expect([i.hour, i.minute], [3, 30]);
    });
    test('US fall-back 01:30 resolves to a single instant at 01:30', () {
      final i = toInstant(w(2026, 11, 1, 1, 30), tz.getLocation('America/New_York'));
      expect([i.hour, i.minute], [1, 30]);
    });
    test('EU fall-back 02:30 resolves at 02:30', () {
      final i = toInstant(w(2026, 10, 25, 2, 30), tz.getLocation('Europe/Berlin'));
      expect([i.hour, i.minute], [2, 30]);
    });
    test('a plain morning alarm keeps its wall time across the DST switch', () {
      final ny = tz.getLocation('America/New_York');
      final before = toInstant(w(2026, 3, 7, 7), ny), after = toInstant(w(2026, 3, 9, 7), ny);
      expect(after.difference(before).inHours, 47); // 48 h of calendar, minus the lost hour
      expect([after.hour, after.minute], [7, 0]);
    });
  });
}

void ringChannelTests() {
  group('ring notification (silent-alarm regression)', () {
    test('three sound tiers cover every alarm sound', () {
      final tiers = {for (final s in kSounds) soundTier(s.id)};
      expect(tiers, {0, 1, 2});
      expect(soundTier('does_not_exist'), 0);
    });
    test('ramped ring files are bundled for Android and iOS (<= 30 s)', () {
      for (var i = 0; i < 3; i++) {
        for (final d in ['android/app/src/main/res/raw', 'ios/Runner']) {
          final f = File('$d/hushbell_ring_$i.wav');
          expect(f.existsSync(), isTrue, reason: f.path);
          expect(f.lengthSync(), lessThan(30 * 22050 * 2 + 100));
        }
      }
      expect(File('ios/Runner.xcodeproj/project.pbxproj').readAsStringSync(), contains('hushbell_ring_2.wav in Resources'));
    });
    test('Android ring notification plays sound, vibrates and loops', () {
      final src = File('lib/services/scheduler.dart').readAsStringSync();
      expect(src, contains('playSound: true'));
      expect(src, contains('RawResourceAndroidNotificationSound'));
      expect(src, contains('enableVibration: true'));
      expect(src, contains('AudioAttributesUsage.alarm'));
      expect(src, contains('Int32List.fromList([4])')); // FLAG_INSISTENT
    });
    test('vibration pattern grows', () {
      final on = [for (var i = 1; i < kRingVibration.length; i += 2) kRingVibration[i]];
      expect(on.first < on.last, isTrue);
    });
  });
}
