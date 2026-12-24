import React from 'react';
import { staticFile } from 'remotion';
import { IconSymbol } from '../components/IconSymbol';
import { WaveBars } from '../components/Icons';
import { BEAT, COLORS, SCENES } from '../data/brand';
import { clamp, easeInOutCubic, easeOutExpo, FrameAudio, lerp, LYRICS } from '../data/utils';

interface Props {
  beat: number; // local 0..24
  audio: FrameAudio;
}

// Show the real synced Verse 1 lines matching the exact audio playing!
// 21.67s: "I been tryna call"
// 24.46s: "I've been on my own for long enough"
// 27.15s: "Maybe you can show me how to love, maybe"
const DISPLAY_LINES = [
  { t: LYRICS[0].t, text: LYRICS[0].text },
  { t: LYRICS[1].t, text: LYRICS[1].text },
  { t: LYRICS[2].t, text: LYRICS[2].text },
  { t: LYRICS[2].t + 3.2, text: "Sin City's cold and empty" },
];

export const Scene05Lyrics: React.FC<Props> = ({ beat, audio }) => {
  const globalSec = (SCENES.lyrics[0] + beat) * BEAT;
  const enter = easeOutExpo(beat / 2.6);
  const exit = easeInOutCubic((beat - 22.0) / 2.0);

  // Determine active line index synced to real LRCLIB vocal timestamps!
  let activeIdx = 0;
  for (let i = 0; i < DISPLAY_LINES.length; i++) {
    if (globalSec >= DISPLAY_LINES[i].t - 0.12) activeIdx = i;
  }
  const activeStart = DISPLAY_LINES[activeIdx].t;
  const activeEnd =
    activeIdx < DISPLAY_LINES.length - 1 ? DISPLAY_LINES[activeIdx + 1].t : activeStart + 3.2;
  const lineProgress = clamp((globalSec - activeStart) / Math.max(1.2, activeEnd - activeStart - 0.35));

  // Smooth vertical scroll position centered on active line
  const smoothIdx = DISPLAY_LINES.reduce((acc, l, i) => {
    const p = easeInOutCubic((globalSec - (l.t - 0.25)) / 0.55);
    return i === 0 ? 0 : lerp(acc, i, p);
  }, 0);

  return (
    <div
      style={{
        position: 'absolute',
        inset: 0,
        display: 'flex',
        alignItems: 'center',
        padding: '0 120px',
        gap: 100,
        overflow: 'hidden',
        opacity: 1 - exit * 0.9,
        transform: `translateY(${exit * -70}px)`,
      }}
    >
      {/* Subtle dark frosted veil so white typography pops cleanly on liquid shader */}
      <div
        style={{
          position: 'absolute',
          inset: 0,
          background:
            'linear-gradient(90deg, rgba(10,8,16,0.28) 0%, rgba(10,8,16,0.12) 44%, rgba(10,8,16,0.44) 100%)',
          pointerEvents: 'none',
        }}
      />

      {/* LEFT: Docked Album Card (inspired by Apple Music concept 0:03.5!) */}
      <div
        style={{
          position: 'relative',
          width: 560,
          flexShrink: 0,
          transform: `translateX(${(1 - enter) * -220}px) scale(${0.92 + enter * 0.08})`,
          opacity: enter,
        }}
      >
        <div
          style={{
            width: 520,
            height: 520,
            borderRadius: 38,
            overflow: 'hidden',
            boxShadow: '0 44px 120px rgba(0,0,0,0.58), 0 0 80px rgba(255,155,70,0.28)',
            border: '2px solid rgba(255,255,255,0.24)',
            transform: `scale(${1 + audio.pulse * 0.015})`,
          }}
        >
          <img
            src={staticFile('covers/c0.jpg')}
            alt="Blinding Lights"
            style={{ width: '100%', height: '100%', objectFit: 'cover' }}
          />
        </div>

        <div style={{ marginTop: 34, display: 'flex', alignItems: 'center', justifyContent: 'space-between', width: 520 }}>
          <div>
            <div style={{ fontFamily: 'SonixHeavy', fontSize: 44, color: COLORS.white, letterSpacing: '-0.03em' }}>
              Blinding Lights
            </div>
            <div style={{ fontFamily: 'SonixBody', fontSize: 27, color: 'rgba(255,248,240,0.78)' }}>
              The Weeknd · After Hours
            </div>
          </div>
          <WaveBars bars={audio.bars.slice(0, 5)} height={44} width={66} color={COLORS.white} gap={6} />
        </div>

        {/* Thin progress line */}
        <div
          style={{
            marginTop: 22,
            width: 520,
            height: 7,
            borderRadius: 4,
            background: 'rgba(255,255,255,0.24)',
            overflow: 'hidden',
          }}
        >
          <div
            style={{
              height: '100%',
              width: `${clamp((globalSec - 6) / 180) * 100}%`,
              background: COLORS.white,
              borderRadius: 4,
            }}
          />
        </div>

        {/* Feature badge below player */}
        <div
          style={{
            marginTop: 30,
            display: 'inline-flex',
            alignItems: 'center',
            gap: 12,
            padding: '12px 24px',
            borderRadius: 99,
            background: 'rgba(10,8,16,0.42)',
            border: '1.5px solid rgba(255,255,255,0.25)',
            backdropFilter: 'blur(18px)',
          }}
        >
          <IconSymbol size={24} color={COLORS.white} idSuffix="lyrics-badge" />
          <span style={{ fontFamily: 'SonixBody', fontSize: 22, fontWeight: 600, color: COLORS.white }}>
            Synced Lyrics · Tap any line to seek
          </span>
        </div>
      </div>

      {/* RIGHT: Real-Time Word-Glow Scrolling Lyrics */}
      <div
        style={{
          position: 'relative',
          flex: 1,
          height: 820,
          overflow: 'hidden',
          display: 'flex',
          flexDirection: 'column',
          justifyContent: 'center',
          transform: `translateX(${(1 - enter) * 180}px)`,
          opacity: enter,
        }}
      >
        {/* Top "SYNCED LYRICS" label */}
        <div
          style={{
            position: 'absolute',
            top: 44,
            left: 0,
            display: 'flex',
            alignItems: 'center',
            gap: 14,
            fontFamily: 'SonixBody',
            fontSize: 22,
            fontWeight: 700,
            letterSpacing: '0.18em',
            textTransform: 'uppercase',
            color: 'rgba(255,248,240,0.82)',
          }}
        >
          <span
            style={{
              width: 12,
              height: 12,
              borderRadius: '50%',
              background: '#fff',
              boxShadow: '0 0 18px #fff',
              transform: `scale(${0.85 + audio.pulse * 0.45})`,
            }}
          />
          Live Synced Lyrics
        </div>

        {/* Scrolling lyric lines */}
        <div style={{ position: 'relative', width: '100%', height: 680 }}>
          {DISPLAY_LINES.map((line, i) => {
            const dist = i - smoothIdx;
            const y = 265 + dist * 204;
            const isActive = i === activeIdx;
            const words = line.text.split(' ');
            const blurPx = isActive ? 0 : Math.min(7, Math.abs(dist) * 4.2);
            const opacity = isActive ? 1 : Math.max(0.16, 0.52 - Math.abs(dist) * 0.2);

            return (
              <div
                key={line.text}
                style={{
                  position: 'absolute',
                  left: 0,
                  right: 0,
                  top: y,
                  transform: `translateY(-50%) scale(${isActive ? 1.02 : 0.93})`,
                  transformOrigin: 'left center',
                  filter: `blur(${blurPx}px)`,
                  opacity,
                  fontFamily: 'SonixHeavy',
                  fontSize: 64,
                  lineHeight: 1.12,
                  letterSpacing: '-0.03em',
                  display: 'flex',
                  flexWrap: 'wrap',
                  columnGap: '0.24em',
                }}
              >
                {words.map((word, wIdx) => {
                  const wStart = wIdx / words.length;
                  const lit = isActive ? clamp((lineProgress - wStart * 0.85) / 0.16) : 0;
                  return (
                    <span
                      key={`${word}-${wIdx}`}
                      style={{
                        color: isActive
                          ? `rgba(255, 250, 244, ${(0.38 + lit * 0.62).toFixed(3)})`
                          : 'rgba(255,248,240,0.88)',
                        textShadow:
                          isActive && lit > 0.45
                            ? '0 0 36px rgba(255, 224, 180, 0.65)'
                            : undefined,
                        display: 'inline-block',
                        transform: isActive ? `translateY(${(1 - lit) * 6}px)` : undefined,
                      }}
                    >
                      {word}
                    </span>
                  );
                })}
              </div>
            );
          })}
        </div>
      </div>
    </div>
  );
};
