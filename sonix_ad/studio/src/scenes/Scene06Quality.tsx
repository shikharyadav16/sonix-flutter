import React from 'react';
import { COLORS } from '../data/brand';
import { clamp, easeInOutCubic, easeOutBack, easeOutExpo, FrameAudio } from '../data/utils';

interface Props {
  beat: number; // local 0..9
  audio: FrameAudio;
}

const RATES = ['48', '96', '160', '320'] as const;

export const Scene06Quality: React.FC<Props> = ({ beat, audio }) => {
  const enter = easeOutExpo(beat / 2.2);
  const exit = easeInOutCubic((beat - 7.8) / 1.2);
  const rateIdx = beat < 1.8 ? 0 : beat < 3.4 ? 1 : beat < 5.0 ? 2 : 3;
  const activeRate = RATES[rateIdx];
  const isMax = rateIdx === 3;
  const stampPop = easeOutBack((beat - 5.1) / 1.2, 2.2);

  // 52 symmetric stereo spectrum bars driven by REAL FFT audioData + wave envelope
  const barCount = 52;
  const bars = Array.from({ length: barCount }, (_, i) => {
    const f = i / (barCount - 1);
    const binIdx = Math.min(9, Math.floor(Math.abs(f - 0.5) * 20));
    const fft = audio.bars[binIdx] ?? 0.3;
    const wave = 0.25 + 0.75 * Math.abs(Math.sin(i * 0.72 + beat * 0.85));
    const arch = 0.28 + 0.72 * Math.sin(Math.PI * f);
    return clamp(fft * 0.7 + wave * 0.45) * arch * (0.55 + rateIdx * 0.17);
  });

  return (
    <div
      style={{
        position: 'absolute',
        inset: 0,
        background: '#faf4ee',
        overflow: 'hidden',
        opacity: 1 - exit * 0.9,
      }}
    >
      {/* Top & Bottom Stereo Spectrum Bars */}
      <div
        style={{
          position: 'absolute',
          top: 0,
          left: 48,
          right: 48,
          height: 220,
          display: 'flex',
          alignItems: 'flex-start',
          justifyContent: 'space-between',
          gap: 10,
        }}
      >
        {bars.map((v, i) => (
          <div
            key={`t-${i}`}
            style={{
              flex: 1,
              height: Math.max(12, v * 210 * enter),
              borderRadius: '0 0 10px 10px',
              background: i / barCount < 0.2 + rateIdx * 0.26 ? COLORS.red : '#e7d5cb',
            }}
          />
        ))}
      </div>
      <div
        style={{
          position: 'absolute',
          bottom: 0,
          left: 48,
          right: 48,
          height: 220,
          display: 'flex',
          alignItems: 'flex-end',
          justifyContent: 'space-between',
          gap: 10,
        }}
      >
        {bars.map((v, i) => (
          <div
            key={`b-${i}`}
            style={{
              flex: 1,
              height: Math.max(12, v * 210 * enter),
              borderRadius: '10px 10px 0 0',
              background: i / barCount < 0.2 + rateIdx * 0.26 ? COLORS.red : '#e7d5cb',
            }}
          />
        ))}
      </div>

      {/* Center Editorial Content */}
      <div
        style={{
          position: 'absolute',
          inset: 0,
          display: 'flex',
          flexDirection: 'column',
          alignItems: 'center',
          justifyContent: 'center',
          transform: `translateY(${(1 - enter) * 140}px) scale(${1 + exit * 0.14})`,
        }}
      >
        <div
          style={{
            fontFamily: 'SonixBody',
            fontSize: 36,
            fontWeight: 600,
            letterSpacing: '0.16em',
            textTransform: 'uppercase',
            color: 'rgba(16,12,24,0.68)',
            marginBottom: 14,
          }}
        >
          Highest Quality · Stream & Download
        </div>

        {/* Giant Odometer */}
        <div
          style={{
            display: 'flex',
            alignItems: 'baseline',
            gap: 28,
            transform: `scale(${1 + (isMax ? audio.pulse * 0.045 : 0.015)})`,
          }}
        >
          <span
            style={{
              fontFamily: 'SonixWide',
              fontSize: 245,
              lineHeight: 0.9,
              letterSpacing: '-0.05em',
              color: COLORS.ink,
              minWidth: 610,
              textAlign: 'right',
              fontVariantNumeric: 'tabular-nums',
            }}
          >
            {activeRate}
          </span>
          <span
            style={{
              fontFamily: 'SonixHeavy',
              fontSize: 124,
              color: COLORS.red,
              letterSpacing: '-0.03em',
            }}
          >
            kbps
          </span>
        </div>

        {/* Selectable Bitrate Tier Pills */}
        <div style={{ display: 'flex', gap: 18, marginTop: 34 }}>
          {RATES.map((r, i) => {
            const selected = i === rateIdx;
            const passed = i <= rateIdx;
            return (
              <div
                key={r}
                style={{
                  width: 196,
                  padding: '16px 0',
                  borderRadius: 99,
                  textAlign: 'center',
                  background: selected ? COLORS.red : passed ? COLORS.ink : '#e6ddd4',
                  color: selected || passed ? '#fff' : 'rgba(16,12,24,0.52)',
                  fontFamily: 'SonixHeavy',
                  fontSize: 28,
                  transform: selected ? 'scale(1.08)' : 'scale(1)',
                  boxShadow: selected ? '0 14px 36px rgba(255,59,71,0.36)' : undefined,
                }}
              >
                {r} kbps
              </div>
            );
          })}
        </div>

        <div
          style={{
            marginTop: 28,
            fontFamily: 'SonixBody',
            fontSize: 28,
            fontWeight: 500,
            color: 'rgba(16,12,24,0.62)',
          }}
        >
          Choose Low, Medium, High, or Very High — your preference stays saved
        </div>
      </div>

      {/* Tilted "STUDIO MAX" Stamp */}
      {beat > 5.1 && (
        <div
          style={{
            position: 'absolute',
            right: 120,
            top: 235,
            width: 210,
            height: 210,
            borderRadius: '50%',
            background: COLORS.ink,
            border: `4px solid ${COLORS.pink}`,
            display: 'flex',
            flexDirection: 'column',
            alignItems: 'center',
            justifyContent: 'center',
            transform: `scale(${stampPop}) rotate(-14deg)`,
            boxShadow: '0 24px 60px rgba(0,0,0,0.3)',
          }}
        >
          <span style={{ fontFamily: 'SonixWide', fontSize: 52, color: COLORS.pink, lineHeight: 1 }}>
            MAX
          </span>
          <span style={{ fontFamily: 'SonixBody', fontSize: 21, fontWeight: 700, color: '#fff', marginTop: 4, letterSpacing: '0.1em' }}>
            FIDELITY
          </span>
        </div>
      )}
    </div>
  );
};
