import 'package:flutter/material.dart';

import '../app_state.dart';
import '../domain/tap_echo.dart';
import 'visuals.dart';

/// Tap Echo: listen to 3-5 soft notes on 4 pads, then repeat them. Fails open after 3 misses.
class EchoPanel extends StatefulWidget {
  const EchoPanel({super.key, required this.state, required this.notes, required this.seed, required this.onDone});
  final AppState state;
  final int notes, seed;
  final VoidCallback onDone;
  @override
  State<EchoPanel> createState() => _EchoPanelState();
}

class _EchoPanelState extends State<EchoPanel> {
  late final EchoSession session = EchoSession(generateEcho(widget.seed, widget.notes));
  int lit = -1;
  bool listening = true, disposed = false;
  AppState get s => widget.state;

  @override
  void initState() {
    super.initState();
    _play();
  }

  @override
  void dispose() {
    disposed = true;
    super.dispose();
  }

  Future<void> _play() async {
    setState(() => listening = true);
    await Future<void>.delayed(s.echoStep);
    for (final p in session.sequence) {
      if (disposed) return;
      setState(() => lit = p);
      s.audio.blip(p);
      await Future<void>.delayed(s.echoStep);
      if (disposed) return;
      setState(() => lit = -1);
      await Future<void>.delayed(s.echoStep ~/ 3);
    }
    if (!disposed) setState(() => listening = false);
  }

  void _tap(int p) {
    if (listening) return;
    s.audio.blip(p);
    setState(() => lit = p);
    Future<void>.delayed(const Duration(milliseconds: 160), () => mounted ? setState(() => lit = -1) : null);
    final r = session.tap(p);
    if (r == EchoResult.complete) {
      widget.onDone();
    } else if (r == EchoResult.wrong) {
      _play();
    } else if (r == EchoResult.failOpen) {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Text(listening ? s.tr('echo_listen') : s.tr('echo_repeat'), key: const Key('echo_hint'), style: t.headlineSmall?.copyWith(color: cs.onSurface)),
      const SizedBox(height: 4),
      Text('${session.index}/${session.sequence.length}', key: const Key('echo_progress'), style: t.titleMedium?.copyWith(color: cs.onSurfaceVariant)),
      const SizedBox(height: 24),
      for (final row in [[0, 1], [2, 3]])
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            for (final p in row)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Semantics(
                  button: true,
                  label: s.tr('pad_$p'),
                  child: AnimatedScale(
                    scale: lit == p ? 1.05 : 1,
                    duration: const Duration(milliseconds: 150),
                    curve: Curves.easeOut,
                    child: Material(
                      color: lit == p ? cs.primary : cs.surface,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        key: Key('pad_$p'),
                        onTap: () => _tap(p),
                        child: SizedBox(
                          width: 128,
                          height: 128,
                          child: RotatedBox(quarterTurns: kPadTurns[p], child: Icon(kPadIcons[p], size: 64, color: lit == p ? cs.onPrimary : cs.onSurfaceVariant)),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ]),
        ),
      const SizedBox(height: 16),
      if (session.failedOpen)
        FilledButton(key: const Key('echo_skip'), onPressed: widget.onDone, child: Text(s.tr('echo_skip_hint')))
      else if (session.misses > 0)
        Text(s.tr('echo_try_again', {'n': '${kMaxMisses - session.misses}'}), style: t.bodyLarge?.copyWith(color: cs.onSurface)),
    ]);
  }
}
