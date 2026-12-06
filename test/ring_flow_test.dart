// Regression tests for review gentle-dawn-alarm-20261206-0347 (findings 1, 2, 3, 5, 6, 10).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hushbell/app_state.dart';
import 'package:hushbell/main.dart';

import 'helpers.dart';

class Clock {
  Clock(this.t);
  DateTime t;
  DateTime call() => t;
  void add(int secs) => t = t.add(Duration(seconds: secs));
}

Future<void> pumpApp(WidgetTester t, AppState s) async {
  await t.binding.setSurfaceSize(const Size(420, 900));
  await t.pumpWidget(HushbellApp(state: s));
  await t.pump();
}

void main() {
  group('notification-started ring never re-rings after snooze/dismiss', () {
    for (final repeating in [false, true]) {
      for (final action in ['snooze', 'dismiss']) {
        test('${repeating ? 'repeating' : 'one-off'} alarm, notification tap -> $action -> ticks', () async {
          final c = Clock(DateTime(2026, 12, 5, 7, 0, 20)); // Saturday
          final (s, _, _) = await makeState(clockFn: c.call);
          final a = s.newAlarm()..hour = 7..minute = 0;
          if (repeating) a.days = [1, 2, 3, 4, 5, 6, 7];
          await s.save(a);
          s.onNotificationTap('ring:${a.id}');
          expect(s.ring?.alarm.id, a.id);
          if (action == 'snooze') {
            await s.snooze();
          } else {
            await s.dismiss();
          }
          for (final step in [1, 29, 30]) {
            c.add(step);
            s.checkDue();
            expect(s.ring, isNull, reason: 'ring came back ${step}s later');
          }
          if (action == 'snooze') {
            // the snooze itself still rings once, 9 min later, with one snooze used
            c.t = DateTime(2026, 12, 5, 7, 9, 21);
            s.checkDue();
            expect(s.ring?.alarm.id, a.id);
            expect(s.ring!.snoozes, 1);
            await s.dismiss();
            c.add(1);
            s.checkDue();
            expect(s.ring, isNull);
          }
        });
      }
    }

    test('launch payload (cold start from the full-screen intent) is handled the same way', () async {
      final c = Clock(DateTime(2026, 12, 5, 7, 0, 3));
      final (s, _, _) = await makeState(clockFn: c.call);
      final a = s.newAlarm()..hour = 7..minute = 0;
      await s.save(a);
      s.startRing(a.id);
      await s.dismiss();
      c.add(1);
      s.checkDue();
      expect(s.ring, isNull);
    });
  });

  group('background ring keeps the system notification', () {
    test('foreground=false: ring starts but notifications are not replaced until resume', () async {
      final c = Clock(DateTime(2026, 12, 5, 7, 0, 1));
      final (s, n, _) = await makeState(clockFn: c.call);
      final a = s.newAlarm()..hour = 7..minute = 0;
      await s.save(a);
      final before = n.replaceCalls;
      s.foreground = false;
      s.checkDue();
      expect(s.ring?.alarm.id, a.id);
      await Future<void>.delayed(Duration.zero);
      expect(n.replaceCalls, before, reason: 'cancelAll would silence the ringing notification');
      s.didChangeAppLifecycleState(AppLifecycleState.resumed);
      await Future<void>.delayed(Duration.zero);
      expect(n.replaceCalls, greaterThan(before));
    });

    test('foreground=true: ring screen takes over and the notification is replaced', () async {
      final c = Clock(DateTime(2026, 12, 5, 7, 0, 1));
      final (s, n, _) = await makeState(clockFn: c.call);
      final a = s.newAlarm()..hour = 7..minute = 0;
      await s.save(a);
      final before = n.replaceCalls;
      s.checkDue();
      await Future<void>.delayed(Duration.zero);
      expect(n.replaceCalls, greaterThan(before));
    });
  });

  test('snooze count survives a process restart (max 3 holds)', () async {
    final st = await testStorage();
    final c = Clock(DateTime(2026, 12, 5, 7, 0, 5));
    final (s, _, _) = await makeState(clockFn: c.call, storage: st);
    final a = s.newAlarm()..hour = 7..minute = 0;
    await s.save(a);
    s.startRing(a.id);
    await s.snooze();
    s.startRing(a.id);
    await s.snooze();
    final (s2, _, _) = await makeState(clockFn: c.call, storage: st);
    s2.startRing(a.id);
    expect(s2.ring!.snoozes, 2);
    await s2.snooze();
    s2.startRing(a.id);
    expect(s2.canSnooze, isFalse);
  });

  test('24 h clock is the default for Turkish, 12 h for English', () async {
    final (en, _, _) = await makeState();
    expect(en.hour24, isFalse);
    final (tr, _, _) = await makeState(init: {'core.language': 'tr'});
    expect(tr.core.l10n.locale.languageCode, 'tr');
    expect(tr.hour24, isTrue);
  });

  testWidgets('iOS (no widget extension): no widget row, Pro text has no widget claim', (t) async {
    final (s, _, _) = await makeState(widgetSupported: false);
    await pumpApp(t, s);
    await t.tap(find.byKey(const Key('nav_settings')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('widget_help')), findsNothing);
    expect(find.textContaining('widget'), findsNothing);
  });

  testWidgets('Android: widget row is shown', (t) async {
    final (s, _, _) = await makeState();
    await pumpApp(t, s);
    await t.tap(find.byKey(const Key('nav_settings')));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.byKey(const Key('widget_help')), 200, scrollable: find.byType(Scrollable).first);
    expect(find.byKey(const Key('widget_help')), findsOneWidget);
  });

  testWidgets('battery row is a neutral hint, not a green check', (t) async {
    final (s, _, _) = await makeState();
    await pumpApp(t, s);
    await t.tap(find.byKey(const Key('nav_settings')));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.byKey(const Key('reliability')), 200, scrollable: find.byType(Scrollable).first);
    await t.tap(find.byKey(const Key('reliability')));
    await t.pumpAndSettle();
    expect(find.byIcon(Icons.info_outline), findsOneWidget);
  });

  testWidgets('flow: notification payload -> ring screen -> Snooze -> tick: stays closed', (t) async {
    final c = Clock(DateTime(2026, 12, 5, 7, 0, 10));
    final (s, _, audio) = await makeState(clockFn: c.call);
    final a = s.newAlarm()..hour = 7..minute = 0;
    await s.save(a);
    await pumpApp(t, s);
    s.onNotificationTap('ring:${a.id}');
    await t.pump();
    expect(find.byKey(const Key('ring_screen')), findsOneWidget);
    expect(find.text('Rising gently'), findsOneWidget);
    await t.tap(find.byKey(const Key('snooze_btn')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('ring_screen')), findsNothing);
    expect(audio.playing, isFalse);
    c.add(1);
    s.checkDue();
    await t.pump();
    expect(find.byKey(const Key('ring_screen')), findsNothing);
  });
}
