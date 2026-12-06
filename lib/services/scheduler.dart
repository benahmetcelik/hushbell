import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../domain/alarm.dart';
import '../domain/next_ring.dart';

/// Growing buzz pattern (ms: wait, on, off, ...) used by the system ring notification.
final Int64List kRingVibration = Int64List.fromList([0, 200, 800, 300, 700, 450, 550, 650, 350, 900, 100, 1200, 100]);

enum PendingKind { ring, pre, chain }

/// Three pre-ramped (10% -> 100% over 28 s) ring files cover the eight alarm sounds.
int soundTier(String soundId) {
  final i = kSounds.indexWhere((s) => s.id == soundId);
  return (i < 0 ? 0 : i) % 3;
}

class PendingRing {
  const PendingRing(this.id, this.at, this.kind, this.alarmId, this.title, this.body, [this.soundTier = 0]);
  final int id;
  final DateTime at; // wall-clock (utc-flagged)
  final PendingKind kind;
  final String alarmId, title, body;
  final int soundTier; // 0..2: which ramped ring file (lullwake_ring_N) the system notification plays
  String get payload => '${kind == PendingKind.pre ? 'pre' : 'ring'}:$alarmId';
}

abstract class AlarmNotifier {
  Future<void> init(void Function(String payload) onTap);
  Future<String?> launchPayload();
  Future<void> replaceAll(List<PendingRing> list);
  Future<PermissionStatus> status();
  Future<void> requestAll();
}

class PermissionStatus {
  const PermissionStatus({this.notifications = false, this.exactAlarm = false, this.fullScreen = false});
  final bool notifications, exactAlarm, fullScreen;
  bool get allGranted => notifications && exactAlarm && fullScreen;
}

class NoopAlarmNotifier implements AlarmNotifier {
  @override
  Future<void> init(void Function(String payload) onTap) async {}
  @override
  Future<String?> launchPayload() async => null;
  @override
  Future<void> replaceAll(List<PendingRing> list) async {}
  @override
  Future<PermissionStatus> status() async => const PermissionStatus();
  @override
  Future<void> requestAll() async {}
}

/// Plans what must be scheduled: a rolling window rebuilt on every edit, snooze, app start/resume and
/// time-zone change. Android: next [androidRings] rings per alarm (AlarmManager.setAlarmClock).
/// iOS: notification chains (a repeating chain per ring until dismissed), window capped at 60 pending.
class AlarmPlanner {
  AlarmPlanner({this.ios = false, this.androidRings = 7, this.iosRings = 14, this.chainLen = 8, this.chainSecs = 45});
  final bool ios;
  final int androidRings, iosRings, chainLen, chainSecs;
  static const iosMaxPending = 60;
  static const androidMaxPending = 64;

  List<PendingRing> plan(
    List<Alarm> alarms,
    Map<String, DateTime> snoozes,
    DateTime now, {
    required String ringTitle,
    required String Function(Alarm) ringBody,
    required String preTitle,
    required String preBody,
  }) {
    final raw = <(DateTime, PendingKind, Alarm)>[];
    for (final a in alarms) {
      if (a.enabled) {
        for (final r in plannedRings(a, now, ios ? iosRings : androidRings)) {
          raw.add((r, PendingKind.ring, a));
          if (a.preAlarmMin != null) {
            final p = preAlarmTime(a, r);
            if (p.isAfter(now)) raw.add((p, PendingKind.pre, a));
          }
        }
      }
      final s = snoozes[a.id];
      if (s != null && s.isAfter(now)) raw.add((s, PendingKind.ring, a));
    }
    raw.sort((x, y) => x.$1.compareTo(y.$1));
    final out = <PendingRing>[];
    var id = 1;
    final cap = ios ? iosMaxPending : androidMaxPending;
    for (final e in raw) {
      final a = e.$3;
      final isPre = e.$2 == PendingKind.pre;
      final title = isPre ? preTitle : (a.label.isEmpty ? ringTitle : a.label);
      final body = isPre ? preBody : ringBody(a);
      final n = (ios && !isPre) ? chainLen : 1;
      if (out.length + n > cap) break;
      for (var i = 0; i < n; i++) {
        out.add(PendingRing(id++, e.$1.add(Duration(seconds: i * chainSecs)), i == 0 ? e.$2 : PendingKind.chain, a.id, title, body, soundTier(a.soundId)));
      }
    }
    return out;
  }
}

/// Maps a wall-clock reading to a real instant in [loc]. Spring-forward gaps move to the next valid
/// minute (02:30 -> 03:30); fall-back ambiguity picks the first occurrence.
tz.TZDateTime toInstant(DateTime w, tz.Location loc) => tz.TZDateTime(loc, w.year, w.month, w.day, w.hour, w.minute, w.second);

class LocalAlarmNotifier implements AlarmNotifier {
  final _plugin = FlutterLocalNotificationsPlugin();
  bool _init = false;
  void Function(String)? _onTap;
  bool get _mobile => !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  Future<void> _ensure() async {
    if (_init || !_mobile) return;
    tzdata.initializeTimeZones();
    try {
      tz.setLocalLocation(tz.getLocation(await FlutterTimezone.getLocalTimezone()));
    } catch (_) {}
    await _plugin.initialize(
      const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(
            requestAlertPermission: false, requestBadgePermission: false, requestSoundPermission: false),
      ),
      onDidReceiveNotificationResponse: (r) {
        final p = r.payload;
        if (p != null) _onTap?.call(p);
      },
    );
    _init = true;
  }

  @override
  Future<void> init(void Function(String payload) onTap) async {
    _onTap = onTap;
    try {
      await _ensure();
    } catch (_) {}
  }

  @override
  Future<String?> launchPayload() async {
    if (!_mobile) return null;
    try {
      await _ensure();
      final d = await _plugin.getNotificationAppLaunchDetails();
      return (d?.didNotificationLaunchApp ?? false) ? d?.notificationResponse?.payload : null;
    } catch (_) {
      return null;
    }
  }

  AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();

  @override
  Future<PermissionStatus> status() async {
    if (!_mobile) return const PermissionStatus();
    try {
      await _ensure();
      if (Platform.isAndroid) {
        final a = _android;
        return PermissionStatus(
          notifications: await a?.areNotificationsEnabled() ?? false,
          exactAlarm: await a?.canScheduleExactNotifications() ?? false,
          fullScreen: true, // checked by the OS at ring time; the checklist links to the settings page
        );
      }
      return const PermissionStatus(notifications: true, exactAlarm: true, fullScreen: true);
    } catch (_) {
      return const PermissionStatus();
    }
  }

  @override
  Future<void> requestAll() async {
    if (!_mobile) return;
    try {
      await _ensure();
      if (Platform.isAndroid) {
        final a = _android;
        await a?.requestNotificationsPermission();
        await a?.requestExactAlarmsPermission();
        await a?.requestFullScreenIntentPermission();
      } else {
        await _plugin
            .resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>()
            ?.requestPermissions(alert: true, sound: true);
      }
    } catch (_) {}
  }

  @override
  Future<void> replaceAll(List<PendingRing> list) async {
    if (!_mobile) return;
    try {
      await _ensure();
      await _plugin.cancelAll();
      for (final r in list) {
        final pre = r.kind == PendingKind.pre;
        await _plugin.zonedSchedule(
          r.id,
          r.title,
          r.body,
          toInstant(r.at, tz.local),
          NotificationDetails(
            android: pre
                ? const AndroidNotificationDetails(
                    'lullwake_pre',
                    'Pre-alarm nudge',
                    importance: Importance.defaultImportance,
                    priority: Priority.defaultPriority,
                    category: AndroidNotificationCategory.reminder,
                    autoCancel: true,
                  )
                : AndroidNotificationDetails(
                    // The channel id carries the sound: channel settings are immutable once created.
                    'lullwake_ring_v2_${r.soundTier}',
                    'Alarms',
                    importance: Importance.max,
                    priority: Priority.max,
                    category: AndroidNotificationCategory.alarm,
                    fullScreenIntent: true,
                    audioAttributesUsage: AudioAttributesUsage.alarm,
                    playSound: true,
                    sound: RawResourceAndroidNotificationSound('lullwake_ring_${r.soundTier}'),
                    enableVibration: true,
                    vibrationPattern: kRingVibration,
                    // FLAG_INSISTENT: the OS loops the ramped sound until the alarm is dismissed, even when
                    // the ring screen never opens (phone unlocked and in use, full-screen intent denied).
                    additionalFlags: Int32List.fromList([4]),
                    autoCancel: true,
                    timeoutAfter: 10 * 60 * 1000,
                  ),
            iOS: DarwinNotificationDetails(
              presentSound: true,
              sound: pre ? null : 'lullwake_ring_${r.soundTier}.wav',
              interruptionLevel: pre ? InterruptionLevel.active : InterruptionLevel.timeSensitive,
            ),
          ),
          payload: r.payload,
          // setAlarmClock: shown as the system "next alarm", exempt from Doze.
          androidScheduleMode: AndroidScheduleMode.alarmClock,
        );
      }
    } catch (_) {}
  }
}
