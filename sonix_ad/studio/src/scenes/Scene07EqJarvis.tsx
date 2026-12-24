import React from 'react';
import { MicIcon, WaveBars } from '../components/Icons';
import { COLORS } from '../data/brand';
import { clamp, easeInOutCubic, easeOutBack, easeOutExpo, FrameAudio, lerp } from '../data/utils';

interface Props {
  beat: number; // local 0..11
  audio: FrameAudio;
}

const EQ_BANDS = ['60 Hz', '230 Hz', '910 Hz', '3.6 kHz', '14 kHz'];
const PRESETS = [
  { name: 'Flat', g: [0, 0, 0, 0, 0], bass: 0 },
  { name: 'Bass Boost', g: [0.85, 0.55, 0.05, 0.15, 0.25], bass: 8 },
  { name: 'Deep Bass', g: [0.95, 0.72, -0.1, 0.22, 0.4], bass: 10 },
];

export const Scene07EqJarvis: React.FC<Props> = ({ beat, audio }) => {
  // Part A (0..6): 5-Band EQ & Bass Boost
  // Part B (6..11): Jarvis Voice Search!
  const split = easeInOutCubic((beat - 5.2) / 1.4);
  const eqEnter = easeOutExpo(beat / 1.8);
  const jarvisEnter = easeOutBack((beat - 5.6) / 1.5, 1.55);
  const exit = easeInOutCubic((beat - 9.9) / 1.1);

  const pIdx = beat < 1.8 ? 0 : beat < 3.5 ? 1 : 2;
  const pPrev = PRESETS[Math.max(0, pIdx - 1)];
  const pCurr = PRESETS[pIdx];
  const pT = easeOutExpo((beat - (pIdx === 1 ? 1.8 : pIdx === 2 ? 3.5 : 0)) / 1.2);
  const bassDb = Math.round(lerp(pPrev.bass, pCurr.bass, pT));

  const transcript = 'Play Blinding Lights';
  const spokenCount = Math.floor(clamp((beat - 6.7) / 2.2) * transcript.length);

  return (
    <div
      style={{
        position: 'absolute',
        inset: 0,
        overflow: 'hidden',
        opacity: 1 - exit * 0.9,
      }}
    >
      {/* PART A: 5-Band Equalizer & Bass Boost */}
      <div
        style={{
          position: 'absolute',
          inset: 0,
          display: 'flex',
          alignItems: 'center',
          justifyContent: 'center',
          gap: 110,
          padding: '0 130px',
          opacity: 1 - split,
          transform: `translateX(${-split * 340}px) scale(${0.92 + eqEnter * 0.08})`,
          pointerEvents: 'none',
        }}
      >
        {/* Left copy */}
        <div style={{ width: 540 }}>
          <div
            style={{
              fontFamily: 'SonixBody',
              fontSize: 23,
              fontWeight: 700,
              letterSpacing: '0.18em',
              textTransform: 'uppercase',
              color: COLORS.cyan,
              marginBottom: 16,
            }}
          >
            Built-in Sound Engine
          </div>
          <div
            style={{
              fontFamily: 'SonixHeavy',
              fontSize: 108,
              lineHeight: 0.96,
              letterSpacing: '-0.04em',
              color: COLORS.white,
            }}
          >
            5-Band
            <br />
            <span style={{ color: '#c084fc' }}>Equalizer.</span>
          </div>
          <div
            style={{
              marginTop: 28,
              fontFamily: 'SonixBody',
              fontSize: 32,
              lineHeight: 1.38,
              color: 'rgba(255,248,240,0.74)',
            }}
          >
            11 studio presets, custom tuning, and up to +10 dB bass boost.
          </div>

          <div style={{ marginTop: 32, display: 'flex', gap: 12, flexWrap: 'wrap' }}>
            {['Flat', 'Bass Boost', 'Rock', 'Pop', 'Electronic', 'Deep Bass'].map((label) => {
              const active = label === pCurr.name;
              return (
                <div
                  key={label}
                  style={{
                    padding: '10px 20px',
                    borderRadius: 99,
                    fontSize: 22,
                    fontFamily: 'SonixBody',
                    fontWeight: 600,
                    background: active ? '#a855f7' : 'rgba(255,255,255,0.08)',
                    color: active ? '#fff' : 'rgba(255,248,240,0.68)',
                    border: `1.5px solid ${active ? '#e9d5ff' : 'rgba(255,255,255,0.14)'}`,
                  }}
                >
                  {label}
                </div>
              );
            })}
          </div>
        </div>

        {/* Right glass EQ console */}
        <div
          style={{
            width: 820,
            padding: '50px 58px',
            borderRadius: 48,
            background: 'linear-gradient(155deg, rgba(24,18,38,0.88), rgba(11,9,18,0.92))',
            border: '2px solid rgba(192,132,252,0.28)',
            boxShadow: '0 44px 120px rgba(0,0,0,0.65), 0 0 90px rgba(139,92,246,0.22)',
            backdropFilter: 'blur(28px)',
          }}
        >
          <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: 42 }}>
            <span style={{ fontFamily: 'SonixHeavy', fontSize: 36, color: COLORS.white }}>
              {pCurr.name}
            </span>
            <div
              style={{
                padding: '10px 22px',
                borderRadius: 99,
                background: 'rgba(56,232,255,0.14)',
                border: '1.5px solid rgba(56,232,255,0.4)',
                fontFamily: 'SonixHeavy',
                fontSize: 26,
                color: COLORS.cyan,
              }}
            >
              Bass +{bassDb} dB
            </div>
          </div>

          {/* 5 Vertical Sliders driven by preset + live FFT */}
          <div style={{ display: 'flex', justifyContent: 'space-between', height: 340, padding: '0 18px' }}>
            {EQ_BANDS.map((label, i) => {
              const targetG = lerp(pPrev.g[i], pCurr.g[i], pT);
              const fft = [audio.bass, audio.lowMid, audio.mid, audio.highMid, audio.treble][i] ?? 0.3;
              const pct = clamp(0.5 + targetG * 0.36 + (fft - 0.5) * 0.14, 0.12, 0.96);

              return (
                <div key={label} style={{ display: 'flex', flexDirection: 'column', alignItems: 'center', gap: 18 }}>
                  <div
                    style={{
                      position: 'relative',
                      width: 24,
                      height: 280,
                      borderRadius: 14,
                      background: 'rgba(255,255,255,0.1)',
                    }}
                  >
                    <div
                      style={{
                        position: 'absolute',
                        bottom: 0,
                        left: 0,
                        right: 0,
                        height: `${pct * 100}%`,
                        borderRadius: 14,
                        background: `linear-gradient(180deg, ${COLORS.cyan}, #a855f7)`,
                        boxShadow: '0 0 26px rgba(168,85,247,0.55)',
                      }}
                    />
                    <div
                      style={{
                        position: 'absolute',
                        bottom: `calc(${pct * 100}% - 19px)`,
                        left: '50%',
                        width: 44,
                        height: 38,
                        borderRadius: 12,
                        background: '#fff',
                        transform: 'translateX(-50%)',
                        boxShadow: '0 6px 20px rgba(0,0,0,0.45)',
                      }}
                    />
                  </div>
                  <span style={{ fontFamily: 'SonixBody', fontSize: 22, fontWeight: 600, color: 'rgba(255,248,240,0.72)' }}>
                    {label}
                  </span>
                </div>
              );
            })}
          </div>
        </div>
      </div>

      {/* PART B: Jarvis Voice Search Orb */}
      {split > 0.01 && (
        <div
          style={{
            position: 'absolute',
            inset: 0,
            display: 'flex',
            flexDirection: 'column',
            alignItems: 'center',
            justifyContent: 'center',
            opacity: split,
            transform: `translateX(${(1 - split) * 280}px)`,
          }}
        >
          {/* Animated concentric glowing rings */}
          {Array.from({ length: 5 }, (_, i) => {
            const s = 1 + i * 0.24 + audio.bass * (0.14 + i * 0.04) + Math.sin(beat * 1.4 + i) * 0.04;
            return (
              <div
                key={i}
                style={{
                  position: 'absolute',
                  top: 390,
                  left: '50%',
                  width: 240,
                  height: 240,
                  borderRadius: '50%',
                  transform: `translate(-50%, -50%) scale(${s})`,
                  border: `2.5px solid rgba(96, 165, 250, ${(0.55 - i * 0.1).toFixed(3)})`,
                  boxShadow: i === 0 ? '0 0 80px rgba(59,130,246,0.55)' : undefined,
                  pointerEvents: 'none',
                }}
              />
            );
          })}

          {/* Glowing Voice Orb */}
          <div
            style={{
              position: 'absolute',
              top: 390,
              left: '50%',
              width: 220,
              height: 220,
              borderRadius: '50%',
              transform: `translate(-50%, -50%) scale(${jarvisEnter * (1 + audio.pulse * 0.08)})`,
              background: 'radial-gradient(circle at 35% 30%, #93c5fd 0%, #3b82f6 48%, #6d28d9 100%)',
              boxShadow: '0 0 95px rgba(59,130,246,0.68), inset 0 4px 28px rgba(255,255,255,0.45)',
              display: 'flex',
              alignItems: 'center',
              justifyContent: 'center',
            }}
          >
            <MicIcon size={92} color="#ffffff" />
          </div>

          {/* Label & Spoken Command Pill */}
          <div style={{ marginTop: 290, textAlign: 'center' }}>
            <div
              style={{
                fontFamily: 'SonixBody',
                fontSize: 24,
                fontWeight: 700,
                letterSpacing: '0.2em',
                textTransform: 'uppercase',
                color: '#93c5fd',
                marginBottom: 14,
              }}
            >
              Jarvis · Hands-Free Voice Search
            </div>
            <div
              style={{
                fontFamily: 'SonixHeavy',
                fontSize: 96,
                letterSpacing: '-0.035em',
                color: COLORS.white,
                lineHeight: 1.04,
              }}
            >
              Just say it.
            </div>
            <div
              style={{
                marginTop: 28,
                display: 'inline-flex',
                alignItems: 'center',
                gap: 24,
                padding: '20px 40px',
                borderRadius: 99,
                background: 'rgba(18,22,42,0.78)',
                border: '2px solid rgba(147,197,253,0.34)',
                backdropFilter: 'blur(20px)',
                minWidth: 590,
                justifyContent: 'space-between',
              }}
            >
              <span style={{ fontFamily: 'SonixBody', fontSize: 38, fontWeight: 600, color: '#fff' }}>
                “{transcript.slice(0, spokenCount)}
                {spokenCount < transcript.length ? '…' : ''}”
              </span>
              <WaveBars bars={audio.bars.slice(0, 6)} height={40} width={72} color="#60a5fa" gap={5} />
            </div>
          </div>
        </div>
      )}
    </div>
  );
};
