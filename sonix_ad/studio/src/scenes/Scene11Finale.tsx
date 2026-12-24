import React from 'react';
import { staticFile } from 'remotion';
import { IconSymbol } from '../components/IconSymbol';
import { COLORS, COVERS } from '../data/brand';
import { clamp, easeInOutCubic, easeOutBack, easeOutExpo, FrameAudio, lerp } from '../data/utils';

interface Props {
  beat: number; // local 0..16
  audio: FrameAudio;
}

export const Scene11Finale: React.FC<Props> = ({ beat, audio }) => {
  // Phase 1 (0..7.2): 30-cover 3D vortex orbiting "Your music. Your way."
  // Phase 2 (7.2..16): Concentric iris collapse -> Exact icon.jpg symbol + "Sonix Music" (UNCLIPPED!)
  const vortexIn = easeOutExpo(beat / 2.4);
  const iris = easeInOutCubic((beat - 5.6) / 1.9);
  const brandMode = beat >= 7.2;

  const collapse = easeOutExpo((beat - 7.2) / 2.2);
  const slideText = easeOutExpo((beat - 8.5) / 1.7);
  const subIn = easeOutExpo((beat - 10.6) / 1.6);

  return (
    <div
      style={{
        position: 'absolute',
        inset: 0,
        background: COLORS.ink,
        overflow: 'hidden',
      }}
    >
      {/* PHASE 1: Orbiting 18-Cover Vortex Ring */}
      {!brandMode && (
        <div
          style={{
            position: 'absolute',
            inset: 0,
            display: 'flex',
            alignItems: 'center',
            justifyContent: 'center',
          }}
        >
          {COVERS.slice(0, 18).map((c, i) => {
            const ang = (i / 18) * Math.PI * 2 + beat * 0.14;
            const x = Math.cos(ang) * 860 * vortexIn;
            const y = Math.sin(ang) * 475 * vortexIn;
            return (
              <img
                key={c.file}
                src={staticFile(`covers/${c.file}`)}
                alt={c.title}
                style={{
                  position: 'absolute',
                  width: 196,
                  height: 196,
                  borderRadius: 22,
                  objectFit: 'cover',
                  transform: `translate(${x}px, ${y}px) rotate(${(ang * 180) / Math.PI + 6}deg) scale(${vortexIn * (1 + audio.pulse * 0.03)})`,
                  boxShadow: '0 22px 60px rgba(0,0,0,0.62)',
                  border: '1.5px solid rgba(255,255,255,0.16)',
                }}
              />
            );
          })}

          <div
            style={{
              textAlign: 'center',
              zIndex: 10,
              transform: `scale(${easeOutBack(beat / 1.8, 1.65)})`,
            }}
          >
            <div style={{ fontFamily: 'SonixWide', fontSize: 138, lineHeight: 0.98, color: COLORS.white, letterSpacing: '-0.04em' }}>
              Your music.
            </div>
            <div
              style={{
                fontFamily: 'SonixWide',
                fontSize: 138,
                lineHeight: 0.98,
                color: COLORS.pink,
                letterSpacing: '-0.04em',
                opacity: easeOutExpo((beat - 1.6) / 1.3),
              }}
            >
              Your way.
            </div>
          </div>

          {/* Expanding concentric rings closing over vortex */}
          {iris > 0 &&
            [COLORS.red, COLORS.ink, COLORS.pink, COLORS.ink, COLORS.red, COLORS.ink].map((col, i) => (
              <div
                key={i}
                style={{
                  position: 'absolute',
                  width: Math.max(0, (2400 - i * 310) * iris),
                  height: Math.max(0, (2400 - i * 310) * iris),
                  borderRadius: '50%',
                  background: col,
                  zIndex: 20 + i,
                }}
              />
            ))}
        </div>
      )}

      {/* PHASE 2: Iconic Brand Lockup (100% UNCLIPPED, exact icon.jpg symbol!) */}
      {brandMode && (
        <div
          style={{
            position: 'absolute',
            inset: 0,
            display: 'flex',
            flexDirection: 'column',
            alignItems: 'center',
            justifyContent: 'center',
            background: COLORS.ink,
          }}
        >
          {/* Ambient radial glow behind final lockup */}
          <div
            style={{
              position: 'absolute',
              width: 1120,
              height: 620,
              borderRadius: '50%',
              background:
                'radial-gradient(ellipse, rgba(255,59,71,0.22) 0%, rgba(255,159,212,0.10) 42%, rgba(9,7,14,0) 75%)',
              filter: 'blur(36px)',
              opacity: clamp(collapse),
            }}
          />

          {/* Collapsing concentric rings */}
          {collapse < 0.99 &&
            [COLORS.red, COLORS.pink, COLORS.ink, COLORS.red, COLORS.ink].map((col, i) => (
              <div
                key={i}
                style={{
                  position: 'absolute',
                  width: Math.max(0, (2400 - i * 340) * (1 - collapse)),
                  height: Math.max(0, (2400 - i * 340) * (1 - collapse)),
                  borderRadius: '50%',
                  border: `3px solid ${col}`,
                  opacity: 1 - collapse,
                  pointerEvents: 'none',
                }}
              />
            ))}

          {/* Centered Logo Row — generous room so NO letter can ever clip! */}
          <div
            style={{
              position: 'relative',
              display: 'flex',
              alignItems: 'center',
              justifyContent: 'center',
              gap: lerp(0, 44, slideText),
              zIndex: 10,
            }}
          >
            <div
              style={{
                transform: `scale(${lerp(1.45, 1, collapse)}) rotate(${(1 - collapse) * -28}deg)`,
                flexShrink: 0,
              }}
            >
              <IconSymbol
                size={196}
                gradient={[COLORS.red, COLORS.pink]}
                glow="rgba(255,80,120,0.42)"
                idSuffix="finale-logo"
              />
            </div>

            {slideText > 0.01 && (
              <div
                style={{
                  overflow: 'hidden',
                  maxWidth: `${slideText * 1340}px`,
                  whiteSpace: 'nowrap',
                  paddingRight: 32, // extra safe clearance for final "c"!
                }}
              >
                <span
                  style={{
                    fontFamily: 'SonixHeavy',
                    fontSize: 152,
                    letterSpacing: '-0.035em',
                    color: COLORS.white,
                    display: 'inline-block',
                    transform: `translateX(${(1 - slideText) * -80}px)`,
                  }}
                >
                  Sonix Music
                </span>
              </div>
            )}
          </div>

          {/* Tagline + CTA Pill */}
          <div
            style={{
              marginTop: 34,
              display: 'flex',
              flexDirection: 'column',
              alignItems: 'center',
              gap: 28,
              opacity: subIn,
              transform: `translateY(${(1 - subIn) * 34}px)`,
              zIndex: 10,
            }}
          >
            <div
              style={{
                fontFamily: 'SonixBody',
                fontSize: 44,
                fontWeight: 600,
                letterSpacing: '0.06em',
                color: COLORS.pink,
              }}
            >
              100% Free. 320 kbps. Press play.
            </div>
            <div
              style={{
                padding: '16px 38px',
                borderRadius: 99,
                border: '1.5px solid rgba(255,255,255,0.22)',
                background: 'rgba(255,255,255,0.06)',
                fontFamily: 'SonixBody',
                fontSize: 24,
                fontWeight: 600,
                letterSpacing: '0.16em',
                textTransform: 'uppercase',
                color: 'rgba(255,248,240,0.78)',
              }}
            >
              19 Themes · Synced Lyrics · Jarvis Voice · Offline Ready
            </div>
          </div>
        </div>
      )}
    </div>
  );
};
