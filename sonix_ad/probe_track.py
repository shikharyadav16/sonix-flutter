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
os.makedirs(DATA_DIR, exist_ok=True)
os.makedirs(PUBLIC, exist_ok=True)

RATE = 48000
FPS = 60
BEAT = 60.0 / 171.0  # 0.35087719s

# Load full first 100s stereo float32 from track.m4a
raw = subprocess.check_output([
    "ffmpeg", "-loglevel", "error",
    "-i", TRACK, "-t", "105",
    "-f", "f32le", "-ar", str(RATE), "-ac", "2", "-"
])
src = np.frombuffer(raw, dtype="<f4").reshape(-1, 2)
print(f"Loaded track: {len(src)/RATE:.2f}s @ {RATE}Hz")

# Find exact beat-phase onset grid around the iconic synth drop (11-16s) and chorus (60-66s)
def rms_env(sig, win=1024):
    mono = np.mean(sig, axis=1)
    n = len(mono) // win
    return np.sqrt(np.mean(mono[:n*win].reshape(n, win)**2, axis=1))

env = rms_env(src, 1024)
env_t = np.arange(len(env)) * (1024 / RATE)
print("RMS jump around synth drop:")
for s in np.arange(10.0, 15.5, 0.5):
    m = (env_t >= s) & (env_t < s + 0.5)
    print(f"  {s:4.1f}s: {env[m].mean():.3f} (max {env[m].max():.3f})")
print("RMS around verse end / pre-chorus / chorus:")
for s in [35.0, 36.0, 37.0, 38.0, 48.0, 49.0, 50.0, 59.0, 60.0, 61.0, 62.0, 82.0, 83.0, 84.0, 85.0, 90.0]:
    m = (env_t >= s) & (env_t < s + 1.0)
    print(f"  {s:4.1f}s: {env[m].mean():.3f} (max {env[m].max():.3f})")
