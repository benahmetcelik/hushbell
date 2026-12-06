import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform;

import 'package:app_core/app_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'data/alarm_repo.dart';
import 'domain/alarm.dart';
import 'domain/next_ring.dart';
import 'services/ring_audio.dart';
import 'services/scheduler.dart';
import 'services/widget_sync.dart';

const kRemoveAds = 'hushbell_remove_ads';
const kPro = 'hushbell_pro';
const kTip = 'hushbell_tip';
const kBundle = 'com.benahmetcelik.hushbell';
const kQuietMinutes = 30; // no interstitial within this window before/after any ring

class RingState {
  RingState(this.alarm, this.startedAt, {this.snoozes = 0});
  final Alarm alarm;
  final DateTime startedAt; // real time
  int snoozes;
}

class AppState extends ChangeNotifier with WidgetsBindingObserver {
  AppState(this.core, this.repo, this.notifier, this.audio, this.widget,
      {DateTime Function()? now, AlarmPlanner? planner, bool? widgetSupported})
      : _now = now ?? DateTime.now,
        widgetSupported = widgetSupported ?? (kIsWeb || !Platform.isIOS),
        planner = planner ?? AlarmPlanner(ios: !kIsWeb && Platform.isIOS) {
    permAsked = core.storage.getBool('hb.perm_asked');
    // 24 h clock is the default for Turkish (and any locale that is not English).
    hour24 = core.storage.getBool('hb.h24', core.l10n.locale.languageCode != 'en');
    themeMode = core.storage.getInt('hb.mode').clamp(0, 2);
    defaultRampSecs = core.storage.getInt('hb.def_ramp', 60);
    defaultSnooze = core.storage.getInt('hb.def_snooze', 9);
    trialUntil = core.storage.getInt('hb.trial_until');
    lastRingMs = core.storage.getInt('hb.last_ring');
    _loadSnoozes();
    WidgetsBinding.instance.addObserver(this);
    core.iap.addListener(notifyListeners);
  }

  final AppCore core;
  final AlarmRepo repo;
  final AlarmNotifier notifier;
  final RingAudio audio;
  final WidgetSink widget;
  final AlarmPlanner planner;
  final DateTime Function() _now;

  /// Home-screen widget exists only on Android (no WidgetKit extension on iOS).
  final bool widgetSupported;
  late bool permAsked, hour24;
  late int themeMode, defaultRampSecs, defaultSnooze, trialUntil, lastRingMs;
  final snoozes = <String, DateTime>{}; // alarmId -> wall time
  RingState? ring;
  bool foreground = true;
  int _ids = 0;
  Timer? _ticker;
  final _handled = <String>{};
  List<PendingRing> lastPlan = const [];
  DateTime? testAt;
  PermissionStatus perms = const PermissionStatus(notifications: true, exactAlarm: true, fullScreen: true);
  Duration echoStep = const Duration(milliseconds: 650);

  DateTime get now => _now();
  DateTime get wallNow => wallFromLocal(_now());
  List<Alarm> get alarms => repo.all;
  bool get isPro => core.entitlements.owns(kPro);
  bool get adsRemoved => core.adsRemoved || isPro;
  bool get trialActive => trialUntil > now.millisecondsSinceEpoch;
  bool canUseSound(String id) => isPro || trialActive || !soundById(id).pro;
  bool get canAdd => !repo.full;

  String newId() => '${_now().microsecondsSinceEpoch}_${_ids++}';
  String tr(String k, [Map<String, String> a = const {}]) => core.l10n.t(k, a);

  void _loadSnoozes() {
    try {
      final c = jsonDecode(core.storage.getString('hb.snooze_counts') ?? '{}') as Map;
      c.forEach((k, v) => _snoozeCounts[k as String] = v as int);
    } catch (_) {}
    try {
      final m = jsonDecode(core.storage.getString('hb.snoozes') ?? '{}') as Map;
      m.forEach((k, v) => snoozes[k as String] = DateTime.fromMillisecondsSinceEpoch(v as int, isUtc: true));
    } catch (_) {}
  }

  Future<void> _saveSnoozes() async {
    await core.storage.setString(
        'hb.snoozes', jsonEncode({for (final e in snoozes.entries) e.key: e.value.millisecondsSinceEpoch}));
    await core.storage.setString('hb.snooze_counts', jsonEncode(_snoozeCounts));
  }

  Future<void> start() async {
    await notifier.init(onNotificationTap);
    final p = await notifier.launchPayload();
    if (p != null) onNotificationTap(p);
    await rebuild();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => checkDue());
  }

  void onNotificationTap(String payload) {
    final parts = payload.split(':');
    if (parts.length < 2) return;
    if (parts[0] == 'ring') startRing(parts.sublist(1).join(':'));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    foreground = state == AppLifecycleState.resumed;
    // Picks up time-zone / DST changes and rolls the window. If a ring started while the app was in
    // the background, this is also the moment the ring screen (and its audio) takes over from the
    // system ring notification, so cancelling that notification is now safe.
    if (foreground) rebuild();
  }

  // ---- scheduling -------------------------------------------------------------------------

  List<Alarm> get _planAlarms => [
        ...alarms,
        if (testAt != null) Alarm(id: '__test', enabled: false, task: TaskType.tapEcho),
      ];

  Future<void> rebuild() async {
    final n = wallNow;
    snoozes.removeWhere((_, t) => t.isBefore(n.subtract(const Duration(minutes: 2))));
    lastPlan = planner.plan(_planAlarms, snoozes, n,
        ringTitle: tr('notif_ring_title'),
        ringBody: (a) => tr('notif_ring_body', {'time': fmtTime(a.hour, a.minute)}),
        preTitle: tr('notif_pre_title'),
        preBody: tr('notif_pre_body'));
    await notifier.replaceAll(lastPlan);
    await refreshPerms();
    await _publishWidget();
  }

  Future<void> refreshPerms() async {
    final p = await notifier.status();
    if (p.notifications != perms.notifications || p.exactAlarm != perms.exactAlarm) {
      perms = p;
      notifyListeners();
    }
  }

  /// True when saved alarms exist but the OS permissions they need are missing.
  bool get mayNotRing => permAsked && alarms.any((a) => a.enabled) && !(perms.notifications && perms.exactAlarm);

  Future<void> _publishWidget() async {
    final n = wallNow;
    final up = <(DateTime, Alarm)>[
      for (final a in alarms)
        if (nextRing(a, n) case final r?) (r, a)
    ]..sort((x, y) => x.$1.compareTo(y.$1));
    String line(DateTime r, Alarm a) => '${tr('wd_${r.weekday}')} ${fmtTime(r.hour, r.minute)}${a.label.isEmpty ? '' : ' · ${a.label}'}';
    await widget.publish(up.isEmpty ? tr('widget_none') : line(up.first.$1, up.first.$2),
        isPro ? [for (final e in up.skip(1).take(2)) line(e.$1, e.$2)] : const []);
  }

  /// Next ring across all alarms (wall time) or null.
  (DateTime, Alarm)? get upNext {
    final n = wallNow;
    (DateTime, Alarm)? best;
    for (final a in alarms) {
      final r = nextRing(a, n);
      if (r != null && (best == null || r.isBefore(best.$1))) best = (r, a);
    }
    return best;
  }

  // ---- ringing ----------------------------------------------------------------------------

  void startRing(String alarmId) {
    if (ring != null) return;
    final a = alarms.where((e) => e.id == alarmId).firstOrNull ??
        (alarmId == '__test' ? Alarm(id: '__test', label: tr('test_alarm'), enabled: false, rampSecs: 30) : null);
    if (a == null) return;
    _markHandled(a);
    ring = RingState(a, _now(), snoozes: _snoozeCounts[a.id] ?? 0);
    lastRingMs = _now().millisecondsSinceEpoch;
    core.storage.setInt('hb.last_ring', lastRingMs);
    notifyListeners();
    // The ring screen takes over: cancelling the system notification stops its looping ramp file.
    // Only when the app is on screen: a paused app renders no frame, so the ring screen's audio
    // would not start and the alarm would go silent. On resume, didChangeAppLifecycleState rebuilds.
    if (foreground) rebuild();
  }

  /// Records the occurrence (and any due snooze) of [a] that is ringing now, so checkDue() never
  /// starts it a second time after snooze/dismiss, whoever started it (notification tap or tick).
  void _markHandled(Alarm a) {
    final n = wallNow;
    if (a.enabled) {
      final r = ringsAfter(a, n.subtract(const Duration(seconds: 61)), 1);
      if (r.isNotEmpty && !r.first.isAfter(n)) _handled.add('${a.id}@${r.first.millisecondsSinceEpoch}');
    }
    final sn = snoozes[a.id];
    if (sn != null && !sn.isAfter(n)) _handled.add('snooze:${a.id}@${sn.millisecondsSinceEpoch}');
  }

  /// Called every second: starts the ring screen when an alarm (or snooze) is due while the app is open.
  void checkDue() {
    if (ring != null) return;
    final n = wallNow;
    final prev = n.subtract(const Duration(seconds: 61));
    for (final a in alarms) {
      if (!a.enabled) continue;
      final r = ringsAfter(a, prev, 1);
      if (r.isEmpty || r.first.isAfter(n)) continue;
      final key = '${a.id}@${r.first.millisecondsSinceEpoch}';
      if (!_handled.add(key)) continue;
      if (a.skipNext && a.repeats) {
        a.skipNext = false;
        repo.upsert(a);
        rebuild();
        notifyListeners();
        continue;
      }
      startRing(a.id);
      return;
    }
    for (final e in snoozes.entries.toList()) {
      if (!e.value.isAfter(n) && n.difference(e.value).inSeconds < 120 && _handled.add('snooze:${e.key}@${e.value.millisecondsSinceEpoch}')) {
        startRing(e.key);
        return;
      }
    }
  }

  bool get canSnooze => ring != null && ring!.snoozes < ring!.alarm.snoozeMax;

  Future<void> snooze() async {
    final r = ring;
    if (r == null || !canSnooze) return;
    await audio.stop();
    r.snoozes++;
    snoozes[r.alarm.id] = wallNow.add(Duration(minutes: r.alarm.snoozeMin));
    ring = null;
    _snoozeCounts[r.alarm.id] = r.snoozes;
    await _saveSnoozes();
    await rebuild();
    notifyListeners();
  }

  final _snoozeCounts = <String, int>{};

  Future<void> dismiss() async {
    final r = ring;
    if (r == null) return;
    await audio.stop();
    snoozes.remove(r.alarm.id);
    _snoozeCounts.remove(r.alarm.id);
    final a = alarms.where((e) => e.id == r.alarm.id).firstOrNull;
    if (a != null && !a.repeats) a.enabled = false;
    if (a != null) await repo.upsert(a);
    ring = null;
    await _saveSnoozes();
    await rebuild();
    notifyListeners();
  }

  Future<void> scheduleTest() async {
    testAt = wallNow.add(const Duration(seconds: 10));
    snoozes['__test'] = testAt!;
    await _saveSnoozes();
    await rebuild();
  }

  // ---- alarms CRUD -------------------------------------------------------------------------

  Alarm newAlarm() => Alarm(id: newId(), rampSecs: defaultRampSecs, snoozeMin: defaultSnooze);

  Future<bool> save(Alarm a) async {
    if (!await repo.upsert(a)) return false;
    snoozes.remove(a.id);
    await rebuild();
    notifyListeners();
    return true;
  }

  Future<void> remove(String id) async {
    await repo.delete(id);
    snoozes.remove(id);
    await rebuild();
    notifyListeners();
  }

  Future<void> toggle(Alarm a, bool on) async {
    a.enabled = on;
    a.skipNext = false;
    await save(a);
  }

  // ---- permissions / settings --------------------------------------------------------------

  Future<void> askPermissions() async {
    permAsked = true;
    await core.storage.setBool('hb.perm_asked', true);
    await notifier.requestAll();
    notifyListeners();
  }

  Future<void> setHour24(bool v) async {
    hour24 = v;
    await core.storage.setBool('hb.h24', v);
    await rebuild();
    notifyListeners();
  }

  /// 0 = follow the device, 1 = light, 2 = dark (one theme, Golden Hour, in both brightnesses).
  Future<void> setThemeMode(int i) async {
    themeMode = i;
    await core.storage.setInt('hb.mode', i);
    notifyListeners();
  }

  Future<void> setDefaults({int? ramp, int? snooze}) async {
    if (ramp != null) {
      defaultRampSecs = ramp;
      await core.storage.setInt('hb.def_ramp', ramp);
    }
    if (snooze != null) {
      defaultSnooze = snooze;
      await core.storage.setInt('hb.def_snooze', snooze);
    }
    notifyListeners();
  }

  String minLabel(int m) => tr('n_min', {'m': '$m'});

  String fmtTime(int h, int m) {
    final mm = m.toString().padLeft(2, '0');
    if (hour24) return '${h.toString().padLeft(2, '0')}:$mm';
    final hh = h % 12 == 0 ? 12 : h % 12;
    return '$hh:$mm ${tr(h < 12 ? 'am' : 'pm')}';
  }

  /// "Rings in 7 h 20 m"
  String ringsIn(DateTime ring) {
    final (h, m) = untilParts(wallNow, ring);
    if (h >= 24) return tr('rings_in_days', {'d': '${h ~/ 24}', 'h': '${h % 24}'});
    return h == 0 ? tr('rings_in_m', {'m': '$m'}) : tr('rings_in_hm', {'h': '$h', 'm': '$m'});
  }

  /// Rewarded: preview the Pro sound sets for 24 hours.
  Future<bool> watchForTrial() async {
    if (isPro || trialActive) return false;
    final ok = await core.ads.showRewarded();
    if (ok) {
      trialUntil = now.add(const Duration(hours: 24)).millisecondsSinceEpoch;
      await core.storage.setInt('hb.trial_until', trialUntil);
      notifyListeners();
    }
    return ok;
  }

  // ---- ads -------------------------------------------------------------------------------

  /// True when an interstitial would break the quiet window around alarms.
  bool inQuietWindow() {
    if (ring != null) return true;
    final since = now.millisecondsSinceEpoch - lastRingMs;
    if (lastRingMs > 0 && since.abs() < kQuietMinutes * 60000) return true;
    final n = wallNow;
    for (final a in alarms) {
      final r = nextRing(a, n);
      if (r != null && r.difference(n).inMinutes < kQuietMinutes) return true;
    }
    return false;
  }

  /// Interstitial at a natural break only (after saving an alarm, leaving Settings). Never in the ring flow.
  Future<bool> naturalBreak(String placement) async {
    if (adsRemoved || inQuietWindow()) return false;
    return core.ads.naturalBreak(placement, adsRemoved: adsRemoved, foreground: foreground);
  }

  @override
  void dispose() {
    _ticker?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}
