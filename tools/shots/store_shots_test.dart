// Store screenshots rendered from the real widgets (real theme, Nunito, Material icons) at 1080x1920.
// Run: flutter test tools/shots/store_shots_test.dart  -> Store/screenshots/{en,tr}/NN_name.png
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lullwake/main.dart';

import '../../test/helpers.dart';

Future<void> _font(String family, List<String> files) async {
  final l = FontLoader(family);
  for (final f in files) {
    l.addFont(Future.value(ByteData.sublistView(File(f).readAsBytesSync())));
  }
  await l.load();
}

Future<void> _shot(WidgetTester t, String path) async {
  await t.pump(const Duration(milliseconds: 400));
  final boundary = t.renderObject<RenderRepaintBoundary>(find.byKey(const Key('shot')));
  await t.runAsync(() async {
    final img = await boundary.toImage(pixelRatio: 3);
    final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
    File(path)
      ..createSync(recursive: true)
      ..writeAsBytesSync(bytes!.buffer.asUint8List());
  });
}

void main() {
  setUpAll(() async {
    await _font('Nunito', [for (final w in ['Regular', 'Medium', 'SemiBold', 'Bold']) 'assets/fonts/Nunito-$w.ttf']);
    final sdk = Platform.environment['FLUTTER_ROOT'] ?? '/Volumes/MacSSD/Developer/flutter';
    await _font('MaterialIcons', ['$sdk/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf']);
  });

  for (final lang in ['en', 'tr']) {
    testWidgets('store screenshots $lang', (t) async {
      debugDisableShadows = false;
      FocusManager.instance.highlightStrategy = FocusHighlightStrategy.alwaysTouch;
      var clock = DateTime(2026, 12, 7, 6, 28); // Monday morning
      final (s, _, _) = await makeState(clockFn: () => clock);
      await s.core.l10n.setPreference(lang);
      final tr = lang == 'tr';
      await s.setHour24(tr); // TR store shots use the 24 h clock the app defaults to for Turkish
      final work = s.newAlarm()
        ..hour = 6
        ..minute = 30
        ..days = [1, 2, 3, 4, 5]
        ..label = tr ? 'İş günü' : 'Workday'
        ..preAlarmMin = 20
        ..rampSecs = 90;
      final weekend = s.newAlarm()
        ..hour = 8
        ..minute = 30
        ..days = [6, 7]
        ..label = tr ? 'Hafta sonu' : 'Weekend'
        ..soundId = 'morning_chime';
      final gym = s.newAlarm()
        ..hour = 5
        ..minute = 45
        ..days = [2, 4]
        ..label = tr ? 'Spor' : 'Gym'
        ..enabled = false;
      for (final a in [work, weekend, gym]) {
        await s.save(a);
      }
      await t.binding.setSurfaceSize(const Size(360, 640));
      t.view.devicePixelRatio = 3;
      addTearDown(() {
        debugDisableShadows = true;
        t.view.resetDevicePixelRatio();
        t.binding.setSurfaceSize(null);
      });
      await t.pumpWidget(RepaintBoundary(key: const Key('shot'), child: LullwakeApp(state: s)));
      await t.pump(const Duration(milliseconds: 500));
      FocusManager.instance.primaryFocus?.unfocus();
      await t.pump(const Duration(milliseconds: 300));
      final dir = 'Store/screenshots/$lang';
      await _shot(t, '$dir/01_alarms.png');

      // Editor, top and ramp section.
      await t.tap(find.byKey(Key('alarm_${work.id}')));
      await t.pump(const Duration(milliseconds: 600));
      await _shot(t, '$dir/02_editor.png');
      // Volume ramp header as the first row under the app bar.
      for (var i = 0; i < 20 && find.byKey(const Key('ramp_header')).evaluate().isEmpty; i++) {
        await t.drag(find.byType(Scrollable).last, const Offset(0, -200));
        await t.pump(const Duration(milliseconds: 200));
      }
      await t.pump(const Duration(milliseconds: 400));
      final sc = Scrollable.of(t.element(find.byKey(const Key('ramp_header'))));
      final top = t.getTopLeft(find.byKey(const Key('ramp_header'))).dy;
      final viewTop = t.getTopLeft(find.byWidget(sc.widget)).dy;
      sc.position.jumpTo(sc.position.pixels + (top - viewTop));
      await t.pump(const Duration(milliseconds: 400));
      await _shot(t, '$dir/03_dawn_ramp.png');
      await t.tap(find.byKey(const Key('save_alarm')));
      await t.pump(const Duration(milliseconds: 600));

      // Ringing: volume has risen for a while.
      s.startRing(work.id);
      await t.pump(const Duration(milliseconds: 200));
      for (var i = 0; i < 40; i++) {
        clock = clock.add(const Duration(seconds: 1));
        await t.pump(const Duration(seconds: 1));
      }
      await _shot(t, '$dir/04_ring.png');
      await t.tap(find.byKey(const Key('wake_btn')));
      await t.pump(const Duration(milliseconds: 600));
      await _shot(t, '$dir/05_tap_echo.png');
      await s.dismiss();
      await t.pump(const Duration(seconds: 2));

      // Settings > Reliability
      if (find.byKey(const Key('perm_ok')).evaluate().isNotEmpty) {
        await t.tap(find.byKey(const Key('perm_ok')));
        await t.pump(const Duration(milliseconds: 600));
      }
      t.widget<NavigationBar>(find.byType(NavigationBar)).onDestinationSelected!(1);
      await t.pump(const Duration(milliseconds: 600));
      for (var i = 0; i < 6 && find.byKey(const Key('reliability')).evaluate().isEmpty; i++) {
        await t.dragFrom(const Offset(180, 500), const Offset(0, -300));
        await t.pump(const Duration(milliseconds: 300));
      }
      t.widget<ListTile>(find.byKey(const Key('reliability'))).onTap!();
      await t.pump(const Duration(milliseconds: 600));
      await _shot(t, '$dir/06_reliability.png');
      debugDisableShadows = true;
    });
  }
}
