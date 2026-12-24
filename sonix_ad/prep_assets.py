import json
import os
import subprocess
import urllib.parse
import urllib.request
import cv2
import librosa
import numpy as np

BASE = r"D:\VS Code\project-temp\song_player_mobile\sonix_ad"
ICON_PATH = r"D:\VS Code\project-temp\song_player_mobile\icon.jpg"
TRACK_PATH = os.path.join(BASE, "track.m4a")
OUT_DIR = os.path.join(BASE, "studio", "public")
os.makedirs(OUT_DIR, exist_ok=True)

# 1. Extract EXACT symbol from the center of icon.jpg (no background square!)
img = cv2.imread(ICON_PATH)
h, w = img.shape[:2]
gray = cv2.cvtColor(img, cv2.COLOR_BGR2GRAY)
_, mask = cv2.threshold(gray, 220, 255, cv2.CHAIN_APPROX_SIMPLE if False else cv2.THRESH_BINARY)
num, labels, stats, _ = cv2.connectedComponentsWithStats(mask)
best = 1 + int(np.argmax(stats[1:, cv2.CC_STAT_AREA]))
sym = (labels == best).astype(np.uint8) * 255
x, y, bw, bh, area = [int(v) for v in stats[best]]
print(f"ICON size={w}x{h} bbox=({x},{y},{bw},{bh}) area={area}")

# Clean smooth anti-aliased transparent PNG of ONLY the center symbol
pad_px = 20
x0, y0 = max(0, x - pad_px), max(0, y - pad_px)
x1, y1 = min(w, x + bw + pad_px), min(h, y + bh + pad_px)
crop_gray = gray[y0:y1, x0:x1].astype(np.float32)
# Smooth anti-aliased luminance alpha from original glow-free core edge
alpha = np.clip((crop_gray - 180.0) / (248.0 - 180.0), 0.0, 1.0)
dilated = cv2.dilate(sym, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (17, 17)))
d_crop = (dilated[y0:y1, x0:x1] > 0).astype(np.float32)
alpha_u8 = (np.clip(alpha * d_crop, 0.0, 1.0) * 255.0).astype(np.uint8)
rgba = np.full((alpha_u8.shape[0], alpha_u8.shape[1], 4), 255, dtype=np.uint8)
rgba[:, :, 3] = alpha_u8
cv2.imwrite(os.path.join(OUT_DIR, "sonix-symbol.png"), rgba)

# Also extract crisp SVG path (outer contour + 2 inner holes: circle & flag rectangle)
contours, hierarchy = cv2.findContours(sym, cv2.RETR_CCOMP, cv2.CHAIN_APPROX_NONE)
scale = 100.0 / bh
svg_pad = 4.0
vw = bw * scale + svg_pad * 2
vh = 100.0 + svg_pad * 2
parts = []
contour_info = []
for i, cnt in enumerate(contours):
    area_c = cv2.contourArea(cnt)
    if area_c < 200:
        continue
    # Very tight Douglas-Peucker so curves stay silky smooth
    eps = 0.0009 * cv2.arcLength(cnt, True)
    approx = cv2.approxPolyDP(cnt, eps, True).reshape(-1, 2)
    pts_str = " L ".join(f"{(float(px) - x) * scale + svg_pad:.2f} {(float(py) - y) * scale + svg_pad:.2f}" for px, py in approx)
    parts.append(f"M {pts_str} Z")
    contour_info.append({"idx": i, "pts": len(approx), "parent": int(hierarchy[0][i][3]), "area": round(area_c, 1)})
full_d = " ".join(parts)
svg_text = f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {vw:.2f} {vh:.2f}"><path fill="#ffffff" fill-rule="evenodd" d="{full_d}"/></svg>'
with open(os.path.join(OUT_DIR, "sonix-symbol.svg"), "w", encoding="utf-8") as f:
    f.write(svg_text)
with open(os.path.join(OUT_DIR, "sonix-symbol.json"), "w", encoding="utf-8") as f:
    json.dump({"viewBox": f"0 0 {vw:.2f} {vh:.2f}", "width": round(vw, 2), "height": round(vh, 2), "d": full_d, "contours": contour_info}, f)
print("SVG contours:", contour_info)

# 2. Analyze track.m4a with librosa (exact beat grid, tempo, downbeats)
y_audio, sr = librosa.load(TRACK_PATH, sr=22050, duration=100.0, mono=True)
tempo, beats = librosa.beat.beat_track(y=y_audio, sr=sr)
beat_times = librosa.frames_to_time(beats, sr=sr)
print(f"TEMPO={float(np.atleast_1d(tempo)[0]):.2f} BPM, n_beats={len(beat_times)}")
print("FIRST_20:", [round(float(t), 3) for t in beat_times[:20]])
print("10..18s:", [round(float(t), 3) for t in beat_times if 10 <= t <= 18])
print("24..31s:", [round(float(t), 3) for t in beat_times if 24 <= t <= 31])
print("58..66s:", [round(float(t), 3) for t in beat_times if 58 <= t <= 66])
print("70..78s:", [round(float(t), 3) for t in beat_times if 70 <= t <= 78])
print("82..90s:", [round(float(t), 3) for t in beat_times if 82 <= t <= 90])

# RMS energy per beat to identify drops
rms = librosa.feature.rms(y=y_audio, frame_length=2048, hop_length=512)[0]
rms_t = librosa.frames_to_time(np.arange(len(rms)), sr=sr, hop_length=512)
print("SECTION_RMS:")
for s in range(0, 92, 4):
    m = (rms_t >= s) & (rms_t < s + 4)
    print(f"  {s:2d}-{s+4:2d}s: {float(np.mean(rms[m])):.4f}")

# 3. Fetch real synced lyrics for Blinding Lights from LRCLIB
try:
    url = "https://lrclib.net/api/get?" + urllib.parse.urlencode({
        "track_name": "Blinding Lights",
        "artist_name": "The Weeknd",
        "album_name": "After Hours",
        "duration": 200,
    })
    req = urllib.request.Request(url, headers={"User-Agent": "SonixAd/1.0"})
    with urllib.request.urlopen(req, timeout=10) as r:
        data = json.loads(r.read().decode("utf-8"))
    synced = data.get("syncedLyrics") or ""
    with open(os.path.join(BASE, "blinding_lights.lrc"), "w", encoding="utf-8") as f:
        f.write(synced)
    print(f"LRCLIB_LINES={len(synced.splitlines())}")
    for line in synced.splitlines()[:25]:
        print("  ", line)
except Exception as e:
    print("LRCLIB_ERR:", e)
