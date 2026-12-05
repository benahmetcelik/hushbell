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
    return Column(mainAxisAlignment: MainAxisAlignment.center, children: [
      Text(listening ? s.tr('echo_listen') : s.tr('echo_repeat'), key: const Key('echo_hint'), style: t.headlineSmall?.copyWith(color: Colors.black87)),
      Text('${session.index}/${session.sequence.length}', key: const Key('echo_progress'), style: const TextStyle(color: Colors.black87)),
      const SizedBox(height: 16),
      for (final row in [[0, 1], [2, 3]])
        Padding(
          padding: const EdgeInsets.all(6),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            for (final p in row)
              Padding(
                padding: const EdgeInsets.all(6),
                child: Semantics(
                  button: true,
                  label: s.tr('pad_$p'),
                  child: GestureDetector(
                    key: Key('pad_$p'),
                    onTap: () => _tap(p),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 120),
                      width: 130,
                      height: 130,
                      decoration: BoxDecoration(
                        color: kPadColors[p].withValues(alpha: lit == p ? 1 : 0.55),
                        borderRadius: BorderRadius.circular(28),
                        border: Border.all(color: Colors.black87, width: lit == p ? 5 : 2),
                        boxShadow: lit == p ? [BoxShadow(color: kPadColors[p], blurRadius: 24, spreadRadius: 4)] : null,
                      ),
                      child: Icon(kPadIcons[p], size: 56, color: Colors.white),
                    ),
                  ),
                ),
              ),
          ]),
        ),
      const SizedBox(height: 12),
      if (session.failedOpen)
        FilledButton(key: const Key('echo_skip'), onPressed: widget.onDone, child: Text(s.tr('echo_skip_hint')))
      else if (session.misses > 0)
        Text(s.tr('echo_try_again', {'n': '${kMaxMisses - session.misses}'}), style: const TextStyle(color: Colors.black87)),
    ]);
  }
}
