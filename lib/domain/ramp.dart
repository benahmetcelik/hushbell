/// Volume 0..1 at [t] seconds into the ring: ease-in-out (smoothstep) from [startPct]/100 to 1 over [secs].
double rampVolume(double t, int startPct, int secs) {
  final s = (startPct / 100).clamp(0.0, 1.0);
  if (secs <= 0 || t >= secs) return 1;
  if (t <= 0) return s;
  final x = t / secs;
  final e = x * x * (3 - 2 * x);
  return s + (1 - s) * e;
}

/// Vibration strength tier 0 (off) .. 3 for a volume.
int vibrationTier(double volume) => volume < 0.3 ? 1 : (volume < 0.7 ? 2 : 3);
