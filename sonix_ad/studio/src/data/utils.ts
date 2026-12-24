import audioData from './audioData.json';
import { BEAT, FPS } from './brand';

export interface FrameAudio {
  bass: number;
  lowMid: number;
  mid: number;
  highMid: number;
  treble: number;
  rms: number;
  bars: number[];
  beat: number;
  beatFrac: number;
  pulse: number; // snappy exponential beat pulse
}

export function getAudioAt(frame: number): FrameAudio {
  const idx = Math.max(0, Math.min(audioData.totalFrames - 1, Math.round(frame)));
  const b = audioData.bands[idx];
  const sec = frame / FPS;
  const beat = sec / BEAT;
  const beatFrac = beat - Math.floor(beat);
  const pulse = Math.exp(-4.8 * (beat % 2)) * 0.6 + Math.exp(-6.0 * beatFrac) * 0.4;
  return {
    bass: b[0] / 1000,
    lowMid: b[1] / 1000,
    mid: b[2] / 1000,
    highMid: b[3] / 1000,
    treble: b[4] / 1000,
    rms: audioData.rms[idx] / 1000,
    bars: audioData.bars[idx].map((v: number) => v / 1000),
    beat,
    beatFrac,
    pulse,
  };
}

export const LYRICS = audioData.lyrics as { t: number; text: string }[];

// Crisp deterministic easing curves (no jank, cinema feel!)
export const clamp = (x: number, lo = 0, hi = 1) => Math.max(lo, Math.min(hi, x));
export const easeOutExpo = (x: number) => {
  const t = clamp(x);
  return t === 1 ? 1 : 1 - Math.pow(2, -10 * t);
};
export const easeOutCubic = (x: number) => 1 - Math.pow(1 - clamp(x), 3);
export const easeInOutCubic = (x: number) => {
  const t = clamp(x);
  return t < 0.5 ? 4 * t * t * t : 1 - Math.pow(-2 * t + 2, 3) / 2;
};
export const easeOutBack = (x: number, c1 = 1.65) => {
  const t = clamp(x) - 1;
  const c3 = c1 + 1;
  return 1 + c3 * t * t * t + c1 * t * t;
};
export const lerp = (a: number, b: number, t: number) => a + (b - a) * t;
export const mixHex = (a: string, b: string, t: number) => {
  const k = clamp(t);
  const pa = parseInt(a.slice(1), 16);
  const pb = parseInt(b.slice(1), 16);
  const r = Math.round(lerp((pa >> 16) & 255, (pb >> 16) & 255, k));
  const g = Math.round(lerp((pa >> 8) & 255, (pb >> 8) & 255, k));
  const bl = Math.round(lerp(pa & 255, pb & 255, k));
  return `#${((1 << 24) + (r << 16) + (g << 8) + bl).toString(16).slice(1)}`;
};
