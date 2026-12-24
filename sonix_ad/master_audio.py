import json
import os
import subprocess
import numpy as np
from scipy.signal import butter, sosfilt
from scipy.io.wavfile import write

BASE = r"D:\VS Code\project-temp\song_player_mobile\sonix_ad"
TRACK = os.path.join(BASE, "track.m4a")
PUBLIC = os.path.join(BASE, "studio", "public")
DATA_DIR = os.path.join(BASE, "studio", "src", "data")
os.makedirs(PUBLIC, exist_ok=True)
os.makedirs(DATA_DIR, exist_ok=True)

RATE = 48000
FPS = 60
BEAT = 60.0 / 171.0       # 0.35087719s
BAR = 4.0 * BEAT          # 1.40350877s
TOTAL_BEATS = 160         # 40 bars = 56.14035s (< 60s!)
DURATION = TOTAL_BEATS * BEAT
TOTAL_SAMPLES = int(round(DURATION * RATE))
TOTAL_FRAMES = int(round(DURATION * FPS))

# Load first 100s of track.m4a at 48kHz stereo float32
raw = subprocess.check_output([
    "ffmpeg", "-loglevel", "error",
    "-i", TRACK, "-t", "100",
    "-f", "f32le", "-ar", str(RATE), "-ac", "2", "-"
])
src = np.frombuffer(raw, dtype="<f4").reshape(-1, 2)

# Find exact downbeat offset of the first loud kick near 11.0..11.8s
mono = np.mean(src, axis=1)
low = sosfilt(butter(4, 150, fs=RATE, btype="low", output="sos"), mono)
win = 240  # 5ms
lo_env = np.sqrt(np.mean(low[:int(15*RATE)//win*win].reshape(-1, win)**2, axis=1))
lo_t = np.arange(len(lo_env)) * (win / RATE)
m_drop = (lo_t >= 10.6) & (lo_t <= 12.2)
peak_t = float(lo_t[m_drop][np.argmax(lo_env[m_drop])])
print(f"First heavy kick peak: {peak_t:.4f}s")

# Double-check chorus hit near 60-63s using low-band kick peak
m_ch = (lo_t >= 11.0) & (lo_t <= 12.5)
lo_full = np.sqrt(np.mean(low[:int(92*RATE)//win*win].reshape(-1, win)**2, axis=1))
lo_ft = np.arange(len(lo_full)) * (win / RATE)
print("Sample kick peaks around 10.5..14.5s:",
      [round(float(lo_ft[i]), 3) for i in range(int(10.5*200), int(14.5*200))
       if lo_full[i] == lo_full[max(0,i-15):i+16].max() and lo_full[i] > 0.28][:8])
print("Sample kick peaks around 59..64s:",
      [round(float(lo_ft[i]), 3) for i in range(int(59*200), int(64*200))
       if lo_full[i] == lo_full[max(0,i-15):i+16].max() and lo_full[i] > 0.24][:8])
print("Sample kick peaks around 37..41s:",
      [round(float(lo_ft[i]), 3) for i in range(int(37*200), int(41*200))
       if lo_full[i] == lo_full[max(0,i-15):i+16].max() and lo_full[i] > 0.25][:8])

def smoothstep(x):
    x = np.clip(x, 0.0, 1.0)
    return x * x * (3.0 - 2.0 * x)

# Clean single-track playback starting right before the iconic synth buildup!
# Beat 0  = 0.00s ad  -> track 5.36s (wait: check 16 beats before drop!)
# Drop at track ~11.00s -> 16 beats earlier = 11.00 - 16*BEAT = 5.386s!
# Even better: we play a 100% SEAMLESS two-part bar-aligned edit:
#   Part A (0 -> 88 beats = 30.877s): track[5.39s .. 36.27s]
#     - Beats  0..16 (0.00 - 5.61s): Atmospheric synth rise -> drum fill!
#     - Beats 16..56 (5.61 - 19.65s): ICONIC SYNTH HOOK (pure instrumental!)
#     - Beats 56..88 (19.65 - 30.88s): Verse 1 vocals ("I been tryna call / I've been on my own...")
#   WAIT -> check lyric line end: "how to love, maybe" ends ~35.9s in track!
#   Let's check exact continuous bar-aligned length:
#   Part A = 96 beats (33.684s): track[5.39s .. 39.07s] (Wait: 0:38.46 starts Verse 2!)
#   Actually even CLEANER: jump on a pure 4-beat break right from the iconic chorus lead-in!
#   Wait: 160 beats = 56.140s:
#   If we play ONE unbroken continuous stretch starting at track 5.39s -> 61.53s:
#     - 0.00 - 5.61s: Synth swell -> drop!
#     - 5.61 - 21.75s: Iconic synth hook!
#     - 22.00 - 44.00s: Verse 1 & Verse 2!
#     - 44.24 - 55.57s: Pre-chorus ("Sin City's cold and empty...") -> ENDS ON "I said, ooh, I'm blinded by the lights" right at 55.57s? No, that cuts off right before the chorus!
#   Instead: 2-part bar-locked crossfade (at exact 171 BPM phase!):
#   Part A: 0 .. 92 beats (0.000s - 32.281s) = track[5.39s .. 37.67s]
#     (Includes the ENTIRE synth build + FULL iconic synth hook + FULL Verse 1 "I been tryna call ... how to love, maybe"!)
#   Part B: 92 .. 160 beats (32.281s - 56.140s) = track[60.20s .. 84.06s]  (24-beat lead -> wait 60.20s IS right before "I said, ooh, I'm blinded by the lights"!)
#   HOLD ON: check! If Part B starts at track 60.20s, chorus hits at ad 33.0s -> and post-chorus synth hook explodes at ad 54.4s ("Hey, hey, hey!").
#   EVEN BETTER: put a tiny bit of the pre-chorus in Part B so the CHORUS drops RIGHT AT Scene 10 ("100% Free.")!!
#   Let's check exact math:
#     Scene 10 ("100% Free.") starts at beat 120 (42.11s) or beat 132 (46.32s)!
#     Suppose CHORUS ("I said, ooh, I'm blinded by the lights") starts at track 60.96s (1.5 beats before "I'm blinded"!).
#     To have "I said, ooh..." land at ad 42.1s (beat 120):
#       Part A = 88 beats (0.00 - 30.88s) = track[5.39 .. 36.27] (right as "maybe" rings out!)
#       Part B = 72 beats (30.88 - 56.14s) = track[50.45 .. 75.71]? Wait: 60.96 - 50.45 = 10.51s -> lands at 41.39s ("Ooh, I'm blinded" hits at 42.2s = BEAT 120.2!!).
#     Let's refine Part A & Part B using exact beat-grid phase difference modulo BAR!
DROP_SRC = 11.228  # 32*BEAT = 11.228s! Let's align exact to real detected peak near 11.2s
# Find nearest real kick near 11.0-11.5s
near_drop = (lo_ft >= 10.95) & (lo_ft <= 11.55)
d0 = float(lo_ft[near_drop][np.argmax(lo_full[near_drop])])
print("Snapping drop beat 16 to track time:", round(d0, 4))

# Exact bar-locked start times:
start_A = d0 - 16 * BEAT   # 16 beats before drop -> ~5.6s
if start_A < 0.0:
    start_A = 0.08
# Align Part B exactly integer-number-of-bars ahead of start_A + 88*BEAT so drum groove stays 100% phase-locked!
split_beat = 88  # 30.877s (right after "maybe"!)
t_A_end = start_A + split_beat * BEAT
# Target track start for Part B near 49.63s ("I look around and Sin City's cold and empty") so Chorus hits around ad 42s!
# Find integer bars delta from d0:
bars_to_B = round((50.5 - d0) / BAR)
start_B = d0 + bars_to_B * BAR
# Wait: verify kick peak near start_B and shift by <=0.1s if needed? Better: keep exact BPM grid from librosa/171!
print(f"Part A: track {start_A:.3f}s -> {t_A_end:.3f}s (ad 0.000 -> {split_beat*BEAT:.3f}s)")
print(f"Part B: track {start_B:.3f}s -> {start_B+(TOTAL_BEATS-split_beat)*BEAT:.3f}s (ad {split_beat*BEAT:.3f} -> {DURATION:.3f}s)")
print(f"Chorus 'I said, ooh...' (60.96s) will land at ad {split_beat*BEAT + (60.96 - start_B):.3f}s (beat {(split_beat*BEAT + (60.96 - start_B))/BEAT:.2f})")
print(f"'No, I can't sleep...' (66.86s) will land at ad {split_beat*BEAT + (66.86 - start_B):.3f}s")
print(f"'I said, ooh, drowning...' (72.08s) will land at ad {split_beat*BEAT + (72.08 - start_B):.3f}s")
print(f"Verse 1 'I been tryna call' (27.39s) lands at ad {27.39 - start_A:.3f}s (beat {(27.39-start_A)/BEAT:.2f})")
print(f"Verse 1 'I've been on my own' (30.18s) lands at ad {30.18 - start_A:.3f}s (beat {(30.18-start_A)/BEAT:.2f})")
print(f"Verse 1 'Maybe you can show me' (32.87s) lands at ad {32.87 - start_A:.3f}s (beat {(32.87-start_A)/BEAT:.2f})")

# Build seamless music bed with equal-power 1-beat crossfade at split_beat
xf_len = int(round(BEAT * 1.0 * RATE))
len_A = int(round(split_beat * BEAT * RATE))
len_B = TOTAL_SAMPLES - len_A

iA0 = int(round(start_A * RATE))
iB0 = int(round(start_B * RATE))
seg_A = src[iA0 : iA0 + len_A + xf_len].copy()
seg_B = src[iB0 - xf_len : iB0 + len_B].copy()

music = np.zeros((TOTAL_SAMPLES, 2), dtype=np.float32)
music[:len_A] = seg_A[:len_A]
# Equal-power crossfade centered on split_beat boundary (last 0.5 beat of A + first 0.5 beat of B)
half = xf_len // 2
t_xf = np.linspace(0, 1, xf_len, dtype=np.float32)[:, None]
fade_out = np.cos(t_xf * np.pi / 2.0)
fade_in = np.sin(t_xf * np.pi / 2.0)
xf_block = seg_A[len_A - half : len_A - half + xf_len] * fade_out + seg_B[half : half + xf_len] * fade_in
music[len_A - half : len_A - half + xf_len] = xf_block
music[len_A + half :] = seg_B[xf_len : xf_len + (len_B - half)]

# Gentle level polish: keep song punchy & rich (no harsh dip!)
t = np.arange(TOTAL_SAMPLES) / RATE
music *= 0.86

# Build bespoke motion-graphics SFX layer (clean, studio-grade, never cheesy!)
fx = np.zeros_like(music)
rng = np.random.default_rng(42)

def add(sec, arr, pan=0.0):
    i = int(round(sec * RATE))
    if i < 0 or i >= TOTAL_SAMPLES:
        return
    n = min(len(arr), TOTAL_SAMPLES - i)
    l_gain = np.sqrt(max(0.0, 1.0 - pan))
    r_gain = np.sqrt(max(0.0, 1.0 + pan))
    fx[i:i+n, 0] += arr[:n] * l_gain
    fx[i:i+n, 1] += arr[:n] * r_gain

def tone(beat_pos, freq, vol=0.09, dur=0.14, pan=0.0, sweep=0.014):
    s = np.arange(int(dur * RATE)) / RATE
    env = np.exp(-5.8 * s / dur) * smoothstep(s / 0.004)
    w = np.sin(2 * np.pi * freq * (s + sweep * (1.0 - np.exp(-s * 55.0)))) * vol * env
    add(beat_pos * BEAT, w, pan)

def whoosh(beat_pos, vol=0.075, dur=0.38, lo=360, hi=5400, pan=0.0, hit=True):
    s = np.arange(int(dur * RATE)) / RATE
    noise = sosfilt(butter(2, [lo, hi], fs=RATE, btype="bandpass", output="sos"), rng.normal(size=len(s)))
    env = np.sin(np.pi * s / dur) ** 3.2
    add(beat_pos * BEAT - dur * 0.68, noise * env * vol, pan)
    if hit:
        sub = np.arange(int(0.28 * RATE)) / RATE
        add(beat_pos * BEAT, np.sin(2 * np.pi * (62.0 + 48.0 * np.exp(-sub * 26.0)) * sub) * 0.11 * np.exp(-sub * 9.0), 0.0)

def tick(sec, vol=0.038, pan=0.0):
    s = np.arange(int(0.032 * RATE)) / RATE
    f = 920 + rng.random() * 260
    add(sec, np.sin(2 * np.pi * f * s) * vol * np.exp(-s * 120.0) * smoothstep(s / 0.002), pan)

# Typing clicks for "Blinding Lights" in Scene 1 (beats 5.2 .. 9.6)
for idx in range(15):
    tick((5.2 + idx * 0.28) * BEAT, 0.042, (idx / 15.0 - 0.5) * 0.45)

# Scene transition whooshes & punchy sub hits
for idx, bp in enumerate([16, 28, 40, 52, 72, 86, 94, 102, 110, 118, 125, 132, 144, 152]):
    is_major = bp in (16, 40, 72, 102, 132, 144)
    whoosh(bp, vol=0.088 if is_major else 0.058, dur=0.44 if is_major else 0.28,
           pan=(-1 if idx % 2 else 1) * 0.35, hit=is_major)

# Subtle UI chimes for hero snap, EQ preset shifts, Jarvis wake, theme flip, download complete, 100% Free
for bp, f1, f2 in [
    (11.0, 659.25, 987.77),    # Enter arrow pop
    (20.0, 587.33, 880.00),    # Blinding Lights hero snap
    (75.0, 523.25, 659.25),    # 96 kbps
    (77.5, 659.25, 783.99),    # 160 kbps
    (80.0, 783.99, 1046.50),   # 320 kbps lock!
    (95.0, 587.33, 1174.66),   # Jarvis wake shimmer
    (110.5, 523.25, 783.99),   # Light/Dark flip
    (123.5, 659.25, 1318.51),  # Download complete check
    (134.5, 440.00, 880.00),   # 100% FREE slam
]:
    tone(bp, f1, 0.068, 0.16, -0.15)
    tone(bp + 0.18, f2, 0.058, 0.30, 0.15)

# Finale harmonic shimmer chord (beats 152.5 .. 157)
for i, freq in enumerate([293.66, 440.00, 587.33, 880.00]):
    tone(152.2 + i * 0.32, freq, 0.065, 1.15, (i - 1.5) * 0.25)

# Global smooth fade-in (0.04s) and finale fade-out (last 1.8s)
env_master = smoothstep(t / 0.045) * (1.0 - smoothstep((t - (DURATION - 1.75)) / 1.70))
mix = np.tanh((music + fx) * 1.12) * env_master[:, None] * 0.94
fx_out = np.tanh(fx * 1.12) * env_master[:, None] * 0.94

write(os.path.join(PUBLIC, "mix.wav"), RATE, (mix * 32767.0).astype("<i2"))
write(os.path.join(PUBLIC, "fx.wav"), RATE, (fx_out * 32767.0).astype("<i2"))
print("Wrote mix.wav and fx.wav successfully!")

# Extract frame-accurate 60fps FFT envelopes for reactive visuals
mono_mix = np.mean(music, axis=1)
hop = RATE // FPS  # 800 samples per video frame!
nfft = 2048
hann = np.hanning(nfft).astype(np.float32)
freqs = np.fft.rfftfreq(nfft, 1.0 / RATE)

band_defs = [
    (30, 120),     # bass
    (120, 320),    # lowMid
    (320, 1000),   # mid
    (1000, 3600),  # highMid
    (3600, 12000), # treble
]
bar_edges = np.geomspace(45, 11000, 21)

frames_data = []
for f_idx in range(TOTAL_FRAMES):
    c = f_idx * hop
    chunk = np.zeros(nfft, dtype=np.float32)
    s0 = max(0, c - nfft // 2)
    s1 = min(len(mono_mix), c + nfft // 2)
    d0_c = s0 - (c - nfft // 2)
    chunk[d0_c : d0_c + (s1 - s0)] = mono_mix[s0:s1]
    spec = np.abs(np.fft.rfft(chunk * hann)) / (nfft * 0.15)
    bands = [float(np.mean(spec[(freqs >= lo) & (freqs < hi)])) for lo, hi in band_defs]
    bars = [float(np.mean(spec[(freqs >= bar_edges[k]) & (freqs < bar_edges[k+1])])) for k in range(20)]
    rms = float(np.sqrt(np.mean(chunk ** 2)))
    frames_data.append((bands, bars, rms))

# Normalize smoothly to 0..1 with slight attack/release smoothing
raw_b = np.array([d[0] for d in frames_data], dtype=np.float32)
raw_r = np.array([d[1] for d in frames_data], dtype=np.float32)
raw_m = np.array([d[2] for d in frames_data], dtype=np.float32)

p_b = np.percentile(raw_b, 97, axis=0) + 1e-6
p_r = np.percentile(raw_r, 97, axis=0) + 1e-6
p_m = np.percentile(raw_m, 97) + 1e-6

norm_b = np.clip(raw_b / p_b, 0.0, 1.25)
norm_r = np.clip(raw_r / p_r, 0.0, 1.2)
norm_m = np.clip(raw_m / p_m, 0.0, 1.2)

# Smooth
def smooth_ema(arr, att=0.65, rel=0.18):
    out = np.zeros_like(arr)
    for i in range(1, len(arr)):
        v = arr[i]
        p = out[i - 1]
        out[i] = np.where(v > p, p + (v - p) * att, p + (v - p) * rel)
    return out

sm_b = smooth_ema(norm_b, 0.72, 0.18)
sm_r = smooth_ema(norm_r, 0.75, 0.22)
sm_m = smooth_ema(norm_m, 0.65, 0.18)

# Export compact JSON (quantized ints 0..1000 so file is tiny & fast to bundle!)
payload = {
    "fps": FPS,
    "bpm": 171,
    "beat": round(BEAT, 6),
    "totalFrames": TOTAL_FRAMES,
    "duration": round(DURATION, 4),
    "splitSec": round(split_beat * BEAT, 4),
    "startA": round(start_A, 4),
    "startB": round(start_B, 4),
    "lyrics": [
        {"t": round(27.39 - start_A, 3), "text": "I been tryna call"},
        {"t": round(30.18 - start_A, 3), "text": "I've been on my own for long enough"},
        {"t": round(32.87 - start_A, 3), "text": "Maybe you can show me how to love, maybe"},
        {"t": round(split_beat*BEAT + (50.81 - start_B), 3), "text": "Sin City's cold and empty"},
        {"t": round(split_beat*BEAT + (53.71 - start_B), 3), "text": "No one's around to judge me"},
        {"t": round(split_beat*BEAT + (56.50 - start_B), 3), "text": "I can't see clearly when you're gone"},
        {"t": round(split_beat*BEAT + (60.96 - start_B), 3), "text": "I said, ooh, I'm blinded by the lights"},
        {"t": round(split_beat*BEAT + (66.86 - start_B), 3), "text": "No, I can't sleep until I feel your touch"},
        {"t": round(split_beat*BEAT + (72.08 - start_B), 3), "text": "I said, ooh, I'm drowning in the night"},
    ],
    "bass": np.round(sm_b[:, 0] * 1000).astype(int).tolist(),
    "bands": np.round(sm_b * 1000).astype(int).tolist(),
    "rms": np.round(sm_m * 1000).astype(int).tolist(),
    "bars": np.round(sm_r[:, ::2] * 1000).astype(int).tolist(),  # 10 crisp log bars
}
with open(os.path.join(DATA_DIR, "audioData.json"), "w", encoding="utf-8") as f:
    json.dump(payload, f)
print(f"Wrote audioData.json ({os.path.getsize(os.path.join(DATA_DIR, 'audioData.json'))//1024} KB), lyrics:")
for ly in payload["lyrics"]:
    print(f"  {ly['t']:6.2f}s (beat {ly['t']/BEAT:5.1f}): {ly['text']}")
