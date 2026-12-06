import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lullwake/app_state.dart';
import 'package:lullwake/domain/alarm.dart';
import 'package:lullwake/domain/tap_echo.dart';
import 'package:lullwake/features/echo_panel.dart';
import 'package:lullwake/main.dart';
import 'package:lullwake/services/scheduler.dart' show PermissionStatus;
import 'package:lullwake/strings.dart';

import 'helpers.dart';

Future<void> pumpApp(WidgetTester t, AppState s) async {
  await t.binding.setSurfaceSize(const Size(420, 900));
  await t.pumpWidget(LullwakeApp(state: s));
  await t.pump();
}

void main() {
  group('l10n', () {
    test('en/tr key parity', () {
      expect(appStrings['tr']!.keys.toSet(), appStrings['en']!.keys.toSet());
      for (final lang in appStrings.keys) {
        expect(appStrings[lang]!.values.every((v) => v.trim().isNotEmpty), isTrue);
      }
    });
    test('every tr()/key literal used in lib exists in en and tr', () {
      final used = <String>{};
      final re = RegExp(r"""(?:tr\(|\.t\()\s*'([a-z0-9_]+)'""");
      for (final f in Directory('lib').listDirectory().where((f) => f.path.endsWith('.dart'))) {
        for (final m in re.allMatches(f.readAsStringSync())) {
          used.add(m.group(1)!);
        }
      }
      expect(used.length, greaterThan(40));
      for (final k in used) {
        if (k.startsWith('core.')) continue;
        expect(appStrings['en']!.containsKey(k), isTrue, reason: 'missing en: $k');
        expect(appStrings['tr']!.containsKey(k), isTrue, reason: 'missing tr: $k');
      }
      for (var i = 1; i <= 7; i++) {
        expect(appStrings['en']!.containsKey('wd_$i'), isTrue);
      }
      for (final snd in kSounds) {
        expect(appStrings['en']!.containsKey('snd_${snd.id}'), isTrue);
      }
    });
    test('audio assets exist for every sound and pad', () {
      for (final snd in kSounds) {
        expect(File('assets/audio/${snd.id}.wav').existsSync(), isTrue, reason: snd.id);
      }
      for (var i = 0; i < 4; i++) {
        expect(File('assets/audio/pad_$i.wav').existsSync(), isTrue);
      }
    });
  });

  group('state', () {
    test('saving schedules and rebuilds on edit, toggle and delete', () async {
      final (s, n, _) = await makeState();
      final a = s.newAlarm()..hour = 7;
      expect(await s.save(a), isTrue);
      expect(n.pending.length, 1);
      await s.toggle(a, false);
      expect(n.pending, isEmpty);
      await s.toggle(a, true);
      expect(n.pending.length, 1);
      await s.remove(a.id);
      expect(n.pending, isEmpty);
    });

    test('snooze: one tap, max 3, schedules +9 min, then none left', () async {
      final (s, n, audio) = await makeState(now: DateTime(2026, 12, 5, 7, 0, 5));
      final a = s.newAlarm()..hour = 7..minute = 0..snoozeMin = 9;
      await s.save(a);
      s.startRing(a.id);
      expect(s.ring, isNotNull);
      for (var i = 0; i < 3; i++) {
        expect(s.canSnooze, isTrue);
        await s.snooze();
        expect(s.ring, isNull);
        expect(s.snoozes[a.id]!.minute, 9);
        expect(audio.playing, isFalse);
        s.startRing(a.id);
      }
      expect(s.canSnooze, isFalse);
      await s.snooze();
      expect(s.ring, isNotNull);
      expect(n.pending, isNotEmpty);
    });

    test('dismiss disables a one-off alarm and clears snooze', () async {
      final (s, n, _) = await makeState();
      final a = s.newAlarm()..hour = 7;
      await s.save(a);
      s.startRing(a.id);
      await s.dismiss();
      expect(s.ring, isNull);
      expect(s.alarms.single.enabled, isFalse);
      expect(n.pending, isEmpty);
    });

    test('repeating alarm stays enabled after dismiss', () async {
      final (s, _, _) = await makeState();
      final a = s.newAlarm()..days = [1, 2, 3, 4, 5];
      await s.save(a);
      s.startRing(a.id);
      await s.dismiss();
      expect(s.alarms.single.enabled, isTrue);
    });

    test('checkDue rings an alarm that came due while the app is open (once)', () async {
      var clock = DateTime(2026, 12, 5, 6, 59, 50);
      TestWidgetsFlutterBinding.ensureInitialized();
      final st = await testStorage();
      final (s0, _, _) = await makeState(storage: st);
      final s = s0;
      final a = s.newAlarm()..hour = 7..minute = 0;
      await s.save(a);
      expect(clock.hour, 6);
      // use a state whose clock is at 07:00:02
      final (s2, _, _) = await makeState(now: DateTime(2026, 12, 5, 7, 0, 2), storage: st);
      s2.checkDue();
      expect(s2.ring?.alarm.id, a.id);
      await s2.dismiss();
      s2.checkDue();
      expect(s2.ring, isNull);
      clock = clock;
    });

    test('skipNext is cleared when the skipped ring passes, without ringing', () async {
      final st = await testStorage();
      final (s, _, _) = await makeState(storage: st);
      final a = s.newAlarm()..hour = 7..days = [1, 2, 3, 4, 5, 6, 7]..skipNext = true;
      await s.repo.upsert(a);
      final (s2, _, _) = await makeState(now: DateTime(2026, 12, 5, 7, 0, 3), storage: st);
      s2.checkDue();
      expect(s2.ring, isNull);
      expect(s2.alarms.single.skipNext, isFalse);
    });

    test('test alarm schedules a ring 10 s ahead', () async {
      final (s, n, _) = await makeState();
      await s.scheduleTest();
      expect(n.pending.single.at.difference(s.wallNow).inSeconds, 10);
      expect(n.pending.single.alarmId, '__test');
    });

    test('rewarded trial unlocks Pro sounds for 24 h only', () async {
      final (s, _, _) = await makeState();
      expect(s.canUseSound('music_box'), isFalse);
      expect(s.canUseSound('soft_bell'), isTrue);
      s.trialUntil = s.now.add(const Duration(hours: 1)).millisecondsSinceEpoch;
      expect(s.canUseSound('music_box'), isTrue);
      s.trialUntil = s.now.subtract(const Duration(hours: 1)).millisecondsSinceEpoch;
      expect(s.canUseSound('music_box'), isFalse);
    });

    test('entitlements: pro implies remove ads', () async {
      final (s, _, _) = await makeState();
      expect(s.adsRemoved, isFalse);
      await s.core.entitlements.grant(kPro);
      expect(s.isPro, isTrue);
      expect(s.adsRemoved, isTrue);
      expect(s.canUseSound('warm_harp'), isTrue);
    });
  });

  group('ad policy (no ads around alarms)', () {
    test('zero ads while ringing', () async {
      final (s, _, _) = await makeState();
      final a = s.newAlarm();
      await s.save(a);
      s.startRing(a.id);
      expect(s.inQuietWindow(), isTrue);
      expect(await s.naturalBreak('x'), isFalse);
    });
    test('quiet window: within 30 min before the next ring', () async {
      final (s, _, _) = await makeState(now: DateTime(2026, 12, 5, 6, 40));
      await s.save(s.newAlarm()..hour = 7);
      expect(s.inQuietWindow(), isTrue);
    });
    test('quiet window: outside it, an hour before', () async {
      final (s, _, _) = await makeState(now: DateTime(2026, 12, 5, 5, 0));
      await s.save(s.newAlarm()..hour = 7);
      expect(s.inQuietWindow(), isFalse);
    });
    test('quiet window: within 30 min after the last ring', () async {
      final (s, _, _) = await makeState(now: DateTime(2026, 12, 5, 12));
      s.lastRingMs = DateTime(2026, 12, 5, 11, 50).millisecondsSinceEpoch;
      expect(s.inQuietWindow(), isTrue);
      s.lastRingMs = DateTime(2026, 12, 5, 10, 0).millisecondsSinceEpoch;
      expect(s.inQuietWindow(), isFalse);
    });
  });

  group('widgets', () {
    testWidgets('empty state, then add an alarm through the editor (screen taps)', (t) async {
      final (s, n, _) = await makeState();
      await pumpApp(t, s);
      expect(find.byKey(const Key('empty_state')), findsOneWidget);
      await t.tap(find.byKey(const Key('add_alarm')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('day_1')));
      await t.enterText(find.byKey(const Key('label_field')), 'Work');
            await t.tap(find.byKey(const Key('save_alarm')));
      await t.pumpAndSettle();
      expect(s.alarms.single.label, 'Work');
      expect(s.alarms.single.days, [1]);
      expect(find.textContaining('Work'), findsOneWidget);
      expect(find.byKey(const Key('perm_ok')), findsOneWidget); // pre-explainer after the first save
      await t.tap(find.byKey(const Key('perm_ok')));
      await t.pumpAndSettle();
      expect(n.permRequests, 1);
      expect(n.pending, isNotEmpty);
    });

    testWidgets('dragging the ramp handles updates start level and length', (t) async {
      final (s, _, _) = await makeState();
      await s.core.entitlements.grant(kPro);
      await pumpApp(t, s);
      await t.tap(find.byKey(const Key('add_alarm')));
      await t.pumpAndSettle();
      final curve = find.byKey(const Key('ramp_curve'));
      await t.scrollUntilVisible(curve, 300, scrollable: find.byType(Scrollable).first);
      await t.pumpAndSettle();
      expect(find.text('Starts at 20% and rises to full over 60 s'), findsOneWidget);
      final box = t.getRect(curve);
      // left handle: drag to the top -> 40 %
      await t.dragFrom(Offset(box.left + 12, box.top + 90), const Offset(0, -100));
      await t.pump();
      expect(find.textContaining('Starts at 40%'), findsOneWidget);
      // right handle: tap-drag far right -> 120 s (Pro)
      await t.tapAt(Offset(box.right - 8, box.top + 20));
      await t.pump();
      expect(find.textContaining('over 120 s'), findsOneWidget);
    });

    testWidgets('free users cannot pick 120 s or a Pro sound (Pro sheet opens)', (t) async {
      final (s, _, _) = await makeState();
      await pumpApp(t, s);
      await t.tap(find.byKey(const Key('add_alarm')));
      await t.pumpAndSettle();
      await t.scrollUntilVisible(find.byKey(const Key('ramp_120')), 300, scrollable: find.byType(Scrollable).first);
      await t.drag(find.byType(Scrollable).first, const Offset(0, -150));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('ramp_120')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('buy_pro')), findsOneWidget);
      expect(s.alarms, isEmpty);
    });

    testWidgets('ring screen: Snooze is one tap', (t) async {
      final (s, _, audio) = await makeState();
      final a = s.newAlarm();
      await s.save(a);
      await pumpApp(t, s);
      s.startRing(a.id);
      await t.pump();
      expect(find.byKey(const Key('ring_screen')), findsOneWidget);
      expect(audio.events, contains('start:soft_bell'));
      await t.tap(find.byKey(const Key('snooze_btn')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('ring_screen')), findsNothing);
      expect(s.snoozes, isNotEmpty);
    });

    testWidgets('ring volume rises while ringing', (t) async {
      final (s, _, audio) = await makeState();
      final a = s.newAlarm()..rampSecs = 30..rampStartPct = 10;
      await s.save(a);
      await pumpApp(t, s);
      s.startRing(a.id);
      await t.pump();
      final v0 = audio.volume;
      await t.pump(const Duration(seconds: 10));
      await t.pump(const Duration(seconds: 10));
      expect(audio.volume, greaterThan(v0));
      await t.tap(find.byKey(const Key('snooze_btn')));
      await t.pumpAndSettle();
    });

    testWidgets('no task: Wake up dismisses', (t) async {
      final (s, _, _) = await makeState();
      final a = s.newAlarm()..task = TaskType.none;
      await s.save(a);
      await pumpApp(t, s);
      s.startRing(a.id);
      await t.pump();
      await t.tap(find.byKey(const Key('wake_btn')));
      await t.pump(const Duration(seconds: 1));
      await t.pumpAndSettle();
      expect(s.ring, isNull);
    });

    testWidgets('Tap Echo: repeating the sequence by tapping the pads dismisses the alarm', (t) async {
      final (s, _, _) = await makeState();
      final a = s.newAlarm()..taskNotes = 3;
      await s.save(a);
      await pumpApp(t, s);
      s.startRing(a.id);
      await t.pump();
      await t.tap(find.byKey(const Key('wake_btn')));
      await t.pump();
      expect(find.byType(EchoPanel), findsOneWidget);
      await t.pump(const Duration(milliseconds: 500)); // playback (5 ms steps)
      final seq = (t.state(find.byType(EchoPanel)) as dynamic).session.sequence as List<int>;
      for (final p in seq) {
        await t.tap(find.byKey(Key('pad_$p')));
        await t.pump(const Duration(milliseconds: 50));
      }
      await t.pump(const Duration(seconds: 2));
      await t.pumpAndSettle();
      expect(s.ring, isNull);
      expect(s.alarms.single.enabled, isFalse);
    });

    testWidgets('Tap Echo fails open after 3 wrong taps and offers one-tap dismiss', (t) async {
      final (s, _, _) = await makeState();
      final a = s.newAlarm();
      await s.save(a);
      await pumpApp(t, s);
      s.startRing(a.id);
      await t.pump();
      await t.tap(find.byKey(const Key('wake_btn')));
      await t.pump(const Duration(milliseconds: 500));
      final seq = (t.state(find.byType(EchoPanel)) as dynamic).session.sequence as List<int>;
      final wrong = (seq[0] + 1) % 4;
      for (var i = 0; i < kMaxMisses; i++) {
        await t.pump(const Duration(milliseconds: 500));
        await t.tap(find.byKey(Key('pad_$wrong')));
        await t.pump(const Duration(milliseconds: 20));
      }
      expect(find.byKey(const Key('echo_skip')), findsOneWidget);
      await t.tap(find.byKey(const Key('echo_skip')));
      await t.pump(const Duration(seconds: 2));
      await t.pumpAndSettle();
      expect(s.ring, isNull);
    });

    testWidgets('settings: banner area, Pro, clock and reliability checklist; Turkish renders', (t) async {
      final (s, _, _) = await makeState();
      await pumpApp(t, s);
      await t.tap(find.byKey(const Key('nav_settings')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('hour24')), findsOneWidget);
      await t.tap(find.byKey(const Key('hour24')));
      await t.pumpAndSettle();
      expect(s.hour24, isTrue);
      await t.tap(find.byKey(const Key('reliability')));
      await t.pumpAndSettle();
      expect(find.text('Notifications'), findsOneWidget);
      expect(find.byKey(const Key('test_alarm')), findsOneWidget);
      await t.tap(find.byKey(const Key('test_alarm')));
      await t.pumpAndSettle();
      expect(s.testAt, isNotNull);
      await s.core.l10n.setPreference('tr');
      await t.pumpAndSettle();
      expect(find.text('Alarm güvenilirliği'), findsWidgets);
    });

    testWidgets('may-not-ring banner shows when permissions are missing', (t) async {
      final (s, n, _) = await makeState();
      n.perms = const PermissionStatus(notifications: false, exactAlarm: false);
      await s.save(s.newAlarm());
      await s.askPermissions();
      await s.refreshPerms();
      await pumpApp(t, s);
      expect(find.byKey(const Key('may_not_ring')), findsOneWidget);
    });

    testWidgets('design: appearance switch drives the theme mode (Golden Hour light/dark)', (t) async {
      final (s, _, _) = await makeState();
      await pumpApp(t, s);
      await t.tap(find.byKey(const Key('nav_settings')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('theme_mode')), findsOneWidget);
      await t.tap(find.text('Dark'));
      await t.pumpAndSettle();
      expect(s.themeMode, 2);
      final app = t.widget<MaterialApp>(find.byType(MaterialApp));
      expect(app.themeMode, ThemeMode.dark);
      expect(app.theme!.colorScheme.primary, const Color(0xFFA16207));
      expect(app.darkTheme!.colorScheme.primary, const Color(0xFFFACC15));
      expect(app.theme!.textTheme.bodyMedium!.fontFamily, 'Nunito');
    });

    testWidgets('design: editor time opens the Material time picker and saves the picked time', (t) async {
      t.view.physicalSize = const Size(1080, 2340);
      t.view.devicePixelRatio = 3;
      addTearDown(t.view.reset);
      final (s, _, _) = await makeState();
      await pumpApp(t, s);
      await t.tap(find.byKey(const Key('add_alarm')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('time_button')));
      await t.pumpAndSettle();
      expect(find.byType(TimePickerDialog), findsOneWidget);
      await t.tap(find.text('OK'));
      await t.pumpAndSettle();
      expect(find.byType(TimePickerDialog), findsNothing);
      await t.tap(find.byKey(const Key('save_alarm')));
      await t.pumpAndSettle();
      expect(s.alarms, hasLength(1));
    });

    testWidgets('design: Pro sheet lists benefits, price button and Restore purchases', (t) async {
      final (s, _, _) = await makeState();
      await pumpApp(t, s);
      await t.tap(find.byKey(const Key('nav_settings')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('pro_row')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('buy_pro')), findsOneWidget);
      expect(find.byKey(const Key('restore_pro')), findsOneWidget);
      expect(find.text('No ads'), findsOneWidget);
      expect(find.textContaining('theme'), findsNothing);
    });

    test('design: UI strings carry no emoji, no exclamation marks and no theme promise', () {
      final emoji = RegExp(r'[\u{1F300}-\u{1FAFF}\u{2600}-\u{27BF}]', unicode: true);
      for (final lang in appStrings.values) {
        for (final v in lang.values) {
          expect(emoji.hasMatch(v), isFalse, reason: v);
          expect(v.contains('!'), isFalse, reason: v);
        }
      }
      expect(appStrings['en']!['pro_list'], isNot(contains('theme')));
    });
    test('brand: Lullwake everywhere, the taken name Hushbell nowhere (review 1224)', () {
      for (final f in ['lib/strings.dart', 'lib/main.dart', 'android/app/src/main/AndroidManifest.xml', 'ios/Runner/Info.plist', 'GameBuild.json', 'Store/listing_en.md', 'Store/listing_tr.md', 'Store/listing_ar.md']) {
        expect(File(f).readAsStringSync().toLowerCase(), isNot(contains('hushbell')), reason: f);
      }
      expect(File('GameBuild.json').readAsStringSync(), contains('com.benahmetcelik.lullwake'));
      expect(File('android/app/build.gradle.kts').readAsStringSync(), contains('applicationId = "com.benahmetcelik.lullwake"'));
      for (final lang in ['en', 'tr']) {
        expect(appStrings[lang]!['widget_title'], isNotEmpty);
      }
    });
  });
}

extension on Directory {
  List<File> listDirectory() => listSync(recursive: true).whereType<File>().toList();
}
