import 'dart:math';

/// Seeded sequence of [n] pads (0..3); never more than 2 identical in a row.
List<int> generateEcho(int seed, int n) {
  final r = Random(seed);
  final out = <int>[];
  while (out.length < n) {
    final p = r.nextInt(4);
    final len = out.length;
    if (len >= 2 && out[len - 1] == p && out[len - 2] == p) continue;
    out.add(p);
  }
  return out;
}

enum EchoResult { progress, complete, wrong, failOpen }

const kMaxMisses = 3;

class EchoSession {
  EchoSession(this.sequence);
  final List<int> sequence;
  int index = 0, misses = 0;
  bool get failedOpen => misses >= kMaxMisses;
  bool get done => index >= sequence.length;

  EchoResult tap(int pad) {
    if (failedOpen) return EchoResult.failOpen;
    if (pad == sequence[index]) {
      index++;
      return done ? EchoResult.complete : EchoResult.progress;
    }
    misses++;
    index = 0;
    return failedOpen ? EchoResult.failOpen : EchoResult.wrong;
  }
}
