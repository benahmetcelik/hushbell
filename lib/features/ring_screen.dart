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
    final bg = Color.lerp(cs.surface, const Color(0xFFFFD27A), reduce ? 0.2 : volume * 0.55)!;
    final t = Theme.of(context).textTheme;
    final now = s.now;
    final hhmm = s.fmtTime(now.hour, now.minute);
    return Material(
      key: const Key('ring_screen'),
      color: bg,
      child: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: good
                ? Column(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(Icons.wb_sunny, size: 96, color: Color(0xFFE8A200)),
                    Text(s.tr('good_morning'), key: const Key('good_morning'), style: t.headlineLarge),
                  ])
                : task
                    ? EchoPanel(state: s, notes: a.taskNotes, seed: now.millisecondsSinceEpoch, onDone: _finish)
                    : Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                        Text(hhmm, style: t.displayLarge?.copyWith(fontWeight: FontWeight.w300, color: Colors.black87)),
                        if (a.label.isNotEmpty) Text(a.label, style: t.headlineSmall?.copyWith(color: Colors.black87)),
                        const SizedBox(height: 12),
                        LinearProgressIndicator(value: volume, minHeight: 6, semanticsLabel: s.tr('volume')),
                        const Spacer(),
                        ExcludeSemantics(
                          child: Opacity(
                            opacity: 0.35 + 0.65 * volume,
                            child: const Icon(Icons.wb_twilight, size: 120, color: Color(0xFFE8A200)),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(s.tr('ring_rising'), style: t.titleMedium?.copyWith(color: Colors.black54)),
                        const Spacer(),
                        SizedBox(
                          width: double.infinity,
                          height: 72,
                          child: FilledButton.tonal(
                            key: const Key('snooze_btn'),
                            onPressed: s.canSnooze ? s.snooze : null,
                            child: Text(s.canSnooze ? s.tr('snooze_for', {'m': '${a.snoozeMin}'}) : s.tr('snooze_used'), style: t.titleLarge?.copyWith(color: cs.onSecondaryContainer)),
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
      ),
    );
  }
}
