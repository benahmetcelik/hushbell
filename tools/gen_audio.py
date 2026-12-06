"""Self-made CC0 audio: synthesises the 8 alarm loops and 4 Tap Echo pad tones (pure python, no samples)."""
import math, wave, struct, random, os
SR = 22050
out = os.path.join(os.path.dirname(__file__), '..', 'assets', 'audio')

def write(name, samples):
    peak = max(1e-9, max(abs(s) for s in samples))
    with wave.open(os.path.join(out, name + '.wav'), 'wb') as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes(b''.join(struct.pack('<h', int(s / peak * 0.8 * 32767)) for s in samples))

def env(t, a, d): return min(1, t / a) * math.exp(-t / d)
def tone(f, t, a=0.01, d=0.6, harm=((1, 1),)):
    return env(t, a, d) * sum(g * math.sin(2 * math.pi * f * h * t) for h, g in harm)

def seq(notes, length, step, **kw):
    n = int(length * SR); buf = [0.0] * n
    for i, f in enumerate(notes):
        s = int(i * step * SR)
        for k in range(int(min(2.5, length) * SR)):
            if s + k >= n: break
            buf[s + k] += tone(f, k / SR, **kw)
    return buf

N = {'C4': 261.63, 'D4': 293.66, 'E4': 329.63, 'G4': 392.0, 'A4': 440.0, 'C5': 523.25, 'E5': 659.25, 'G5': 783.99, 'A5': 880.0, 'C6': 1046.5}
write('soft_bell', seq([N['G4'], N['C5'], N['E5']], 6, 1.6, d=0.9, harm=((1, 1), (2.76, .25), (5.4, .08))))
write('morning_chime', seq([N['C5'], N['E5'], N['G5'], N['C6']], 6, 0.9, d=0.7, harm=((1, 1), (3, .15))))
pad = []
for i in range(6 * SR):
    t = i / SR
    pad.append(sum(math.sin(2 * math.pi * f * t) for f in (110, 164.8, 220, 277.2)) * (0.6 + 0.4 * math.sin(2 * math.pi * t / 6)))
write('low_pad', pad)
random.seed(7)
bird = [0.0] * (6 * SR)
for start in (0.2, 1.4, 2.5, 3.9, 5.0):
    f0 = random.choice((2200, 2600, 3000))
    for k in range(int(0.35 * SR)):
        t = k / SR
        bird[int(start * SR) + k] += math.sin(2 * math.pi * (f0 + 600 * math.sin(2 * math.pi * 14 * t)) * t) * math.sin(math.pi * t / 0.35) ** 2 * 0.6
write('birdsong_air', bird)
write('music_box', seq([N['E5'], N['G5'], N['C6'], N['G5'], N['E5'], N['A5']], 6, 0.8, a=0.003, d=0.35, harm=((1, 1), (4, .3))))
write('warm_harp', seq([N['C4'], N['E4'], N['G4'], N['C5'], N['E5'], N['G5']], 6, 0.7, a=0.004, d=0.8, harm=((1, 1), (2, .4), (3, .2))))
write('wind_chimes', seq([N['A5'], N['E5'], N['C6'], N['G5'], N['A4']], 6, 1.1, d=1.1, harm=((1, 1), (2.76, .3), (5.4, .1), (8.9, .05))))
write('slow_marimba', seq([N['C4'], N['G4'], N['E4'], N['A4']], 6, 1.4, a=0.002, d=0.45, harm=((1, 1), (4, .35), (10, .08))))
for i, f in enumerate((N['C5'], N['E5'], N['G5'], N['A5'])):
    write(f'pad_{i}', [tone(f, k / SR, a=0.005, d=0.25, harm=((1, 1), (2, .2))) for k in range(int(0.7 * SR))])

# Ramped ring files for the system notification (Android res/raw + iOS Runner bundle): 28 s, volume 10% -> 100%.
def ramped(src, dst, secs=28):
    with wave.open(os.path.join(out, src + '.wav')) as w:
        frames = w.readframes(w.getnframes())
    s = struct.unpack('<%dh' % (len(frames) // 2), frames)
    n = secs * SR
    res = [s[i % len(s)] * (0.10 + 0.90 * i / n) for i in range(n)]
    for d in (os.path.join(os.path.dirname(__file__), '..', 'android', 'app', 'src', 'main', 'res', 'raw'),
              os.path.join(os.path.dirname(__file__), '..', 'ios', 'Runner')):
        os.makedirs(d, exist_ok=True)
        with wave.open(os.path.join(d, dst + '.wav'), 'wb') as w:
            w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
            w.writeframes(b''.join(struct.pack('<h', int(x)) for x in res))
for i, src in enumerate(('soft_bell', 'warm_harp', 'morning_chime')):
    ramped(src, f'lullwake_ring_{i}', 28)
