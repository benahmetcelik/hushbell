import 'dart:async';

import 'package:flutter/material.dart';

import '../app_state.dart';
import '../domain/alarm.dart';
import '../domain/ramp.dart';
import 'echo_panel.dart';

/// Full-screen ringing overlay. Never shows an ad.
class RingScreen extends StatefulWidget {
  const RingScreen({super.key, required this.state});
  final AppState state;
  @override
  State<RingScreen> createState() => _RingScreenState();
}

class _RingScreenState extends State<RingScreen> {
  Timer? _t;
  double elapsed = 0, volume = 0;
  bool task = false, good = false;
  AppState get s => widget.state;
  Alarm get a => s.ring!.alarm;

  @override
  void initState() {
    super.initState();
    volume = rampVolume(0, a.rampStartPct, a.rampSecs);
    s.audio.start(a.soundId, volume);
    _t = Timer.periodic(const Duration(milliseconds: 500), (_) => _tick());
  }

  void _tick() {
    if (!mounted || s.ring == null) return;
    elapsed += 0.5;
    final v = rampVolume(elapsed, a.rampStartPct, a.rampSecs);
    s.audio.setVolume(v);
    if (a.vibrateRamp && elapsed % 2 == 0) s.audio.vibrate(v);
    setState(() => volume = v);
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  Future<void> _wake() async {
    if (a.task == TaskType.tapEcho && !task) {
      setState(() => task = true);
    } else {
      await _finish();
    }
  }

  Future<void> _finish() async {
    setState(() => good = true);
    await Future<void>.delayed(const Duration(milliseconds: 900));
    await s.dismiss();
  }

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.of(context).disableAnimations;
    final cs = Theme.of(context).colorScheme;
    // One hero surface per screen: the background warms from surface to primaryContainer as the volume rises.
    final bg = Color.lerp(cs.surface, cs.primaryContainer, reduce ? 0.5 : volume)!;
    final t = Theme.of(context).textTheme;
    final now = s.now;
    final hhmm = s.fmtTime(now.hour, now.minute);
    return Material(
      key: const Key('ring_screen'),
      color: bg,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 32, 24, 24),
          child: good
              ? Center(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.wb_sunny_rounded, size: 96, color: cs.primary),
                    const SizedBox(height: 16),
                    Text(s.tr('good_morning'), key: const Key('good_morning'), style: t.headlineLarge?.copyWith(color: cs.onSurface)),
                  ]),
                )
              : task
                  ? Center(child: EchoPanel(state: s, notes: a.taskNotes, seed: now.millisecondsSinceEpoch, onDone: _finish))
                  : Column(children: [
                      Text(hhmm, style: t.displayLarge?.copyWith(fontSize: 72, fontWeight: FontWeight.w700, color: cs.onSurface)),
                      if (a.label.isNotEmpty) Text(a.label, style: t.headlineSmall?.copyWith(color: cs.onSurface)),
                      const Spacer(),
                      ExcludeSemantics(child: Icon(Icons.wb_twilight_rounded, size: 120, color: cs.primary)),
                      const SizedBox(height: 16),
                      Text(s.tr('ring_rising'), style: t.titleMedium?.copyWith(color: cs.onSurfaceVariant)),
                      const SizedBox(height: 12),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: volume,
                          minHeight: 8,
                          color: cs.primary,
                          backgroundColor: cs.surfaceContainerHighest,
                          semanticsLabel: s.tr('volume'),
                        ),
                      ),
                      const Spacer(),
                      SizedBox(
                        width: double.infinity,
                        height: 64,
                        child: FilledButton.tonal(
                          key: const Key('snooze_btn'),
                          style: FilledButton.styleFrom(backgroundColor: cs.surface, foregroundColor: cs.onSurface),
                          onPressed: s.canSnooze ? s.snooze : null,
                          child: Text(s.canSnooze ? s.tr('snooze_for', {'m': '${a.snoozeMin}'}) : s.tr('snooze_used'), style: t.titleLarge?.copyWith(color: s.canSnooze ? cs.onSurface : null)),
                        ),
                      ),
                      const SizedBox(height: 16),
                      SizedBox(
                        width: double.infinity,
                        height: 72,
                        child: FilledButton(key: const Key('wake_btn'), onPressed: _wake, child: Text(s.tr('wake_up'), style: t.titleLarge?.copyWith(color: cs.onPrimary))),
                      ),
                    ]),
        ),
      ),
    );
  }
}
