import React from 'react';
import { staticFile } from 'remotion';
import { COLORS, COVERS } from '../data/brand';
import { clamp, easeInOutCubic, easeOutBack, easeOutExpo, FrameAudio } from '../data/utils';

interface Props {
  beat: number; // local 0..12
  audio: FrameAudio;
}

const GRID = [
  1, 2, 5, 12, 19, 7, 18, 10,
  3, 9, 15, 4, 11, 8, 13, 14,
  21, 22, 6, 20, 25, 29, 17, 23,
  24, 26, 27, 28, 16, 0,
];

export const Scene03Collage: React.FC<Props> = ({ beat, audio }) => {
  const spread = easeOutExpo(beat / 2.8);
  const exit = easeInOutCubic((beat - 10.2) / 1.8);
  const secondPhrase = beat >= 6.0;
  const wordPop = easeOutBack(((secondPhrase ? beat - 6.0 : beat) - 0.15) / 1.5, 1.85);

  return (
    <div
      style={{
        position: 'absolute',
        inset: 0,
        overflow: 'hidden',
        perspective: 1400,
      }}
    >
      {/* 3D Depth Floating Wall of 30 real album covers */}
      {GRID.slice(0, 24).map((idx, i) => {
        const col = i % 8;
        const row = Math.floor(i / 8);
        // Leave clear breathing zone in the center for bold kinetic typography
        if (row === 1 && col >= 2 && col <= 5) return null;

        const baseX = (col - 3.5) * 265 + Math.sin(i * 4.1) * 32;
        const baseY = (row - 1) * 370 + Math.cos(i * 2.7) * 26;
        const driftX = Math.sin(beat * 0.42 + i * 0.9) * 20;
        const driftY = Math.cos(beat * 0.36 + i * 1.1) * 16;
        const zDepth = ((i * 73) % 240) - 90;
        const size = 185 + ((i * 43) % 72);
        const item = COVERS[idx % COVERS.length];
        const delay = ((Math.abs(col - 3.5) + Math.abs(row - 1)) * 0.2);
        const k = easeOutExpo((beat - delay) / 2.4);

        return (
          <img
            key={`${item.file}-${i}`}
            src={staticFile(`covers/${item.file}`)}
            alt={item.title}
            style={{
              position: 'absolute',
              left: '50%',
              top: '50%',
              width: size,
              height: size,
              borderRadius: 20,
              objectFit: 'cover',
              transform: `translate(-50%, -50%) translate3d(${(baseX + driftX) * spread * (1 + exit * 1.45)}px, ${(baseY + driftY) * spread * (1 + exit * 1.45)}px, ${zDepth * spread}px) rotate(${Math.cos(i + beat * 0.32) * 8}deg) scale(${k * (1 + audio.pulse * 0.045) * (1 + exit * 0.6)})`,
              boxShadow: '0 24px 64px rgba(0,0,0,0.6)',
              border: '1px solid rgba(255,255,255,0.14)',
              opacity: clamp(k * 1.15) * (1 - exit * 0.85),
            }}
          />
        );
      })}

      {/* Dark scrim behind typography so legibility is razor-sharp */}
      <div
        style={{
          position: 'absolute',
          inset: 0,
          background:
            'radial-gradient(ellipse 52% 38% at 50% 50%, rgba(9,7,14,0.86) 0%, rgba(9,7,14,0.32) 65%, rgba(9,7,14,0) 100%)',
          pointerEvents: 'none',
        }}
      />

      {/* Bold Kinetic Headline */}
      <div
        style={{
          position: 'absolute',
          inset: 0,
          display: 'flex',
          flexDirection: 'column',
          alignItems: 'center',
          justifyContent: 'center',
          transform: `scale(${wordPop * (1 + exit * 0.45)})`,
          opacity: clamp(wordPop * 1.4) * (1 - exit),
        }}
      >
        <div
          style={{
            fontFamily: 'SonixWide',
            fontSize: secondPhrase ? 168 : 196,
            letterSpacing: '-0.045em',
            lineHeight: 0.96,
            color: secondPhrase ? COLORS.pink : COLORS.white,
            textShadow: secondPhrase
              ? '0 20px 80px rgba(255,159,212,0.45)'
              : '0 20px 80px rgba(0,0,0,0.75)',
            textAlign: 'center',
          }}
        >
          {secondPhrase ? 'Every vibe.' : 'One app.'}
        </div>
        <div
          style={{
            marginTop: 26,
            fontFamily: 'SonixBody',
            fontSize: 34,
            fontWeight: 500,
            letterSpacing: '0.16em',
            textTransform: 'uppercase',
            color: 'rgba(255,248,240,0.76)',
          }}
        >
          {secondPhrase ? 'Global hits · English & Hindi' : 'Millions of songs, ready to play'}
        </div>
      </div>

      {/* Smooth vertical curtain wipe into Player */}
      {exit > 0 && (
        <div
          style={{
            position: 'absolute',
            left: 0,
            right: 0,
            bottom: 0,
            height: `${exit * 100}%`,
            background: 'linear-gradient(135deg, rgba(64,12,48,0.92), rgba(220,38,60,0.92))',
            pointerEvents: 'none',
          }}
        />
      )}
    </div>
  );
};
