import React from 'react';
import { staticFile } from 'remotion';
import { PauseIcon, SkipIcon } from '../components/Icons';
import { COLORS, THEMES, ThemeSpec } from '../data/brand';
import { clamp, easeInOutCubic, easeOutExpo, FrameAudio, lerp } from '../data/utils';

interface Props {
  beat: number; // local 0..14
  audio: FrameAudio;
}

const ThemePhoneCard: React.FC<{
  spec: ThemeSpec;
  light?: boolean;
  scale?: number;
  width?: number;
}> = ({ spec, light = false, scale = 1, width = 390 }) => {
  const [bg, surface, accent, secondary] = light ? spec.light : spec.dark;
  const ink = light ? '#17161c' : '#fafafa';
  const h = width * 1.56;
  return (
    <div
      style={{
        width,
        height: h,
        borderRadius: 42,
        background: bg,
        border: `2px solid ${light ? 'rgba(0,0,0,0.1)' : 'rgba(255,255,255,0.16)'}`,
        boxShadow: light
          ? '0 32px 84px rgba(0,0,0,0.16)'
          : '0 36px 96px rgba(0,0,0,0.58)',
        padding: '32px 30px',
        display: 'flex',
        flexDirection: 'column',
        alignItems: 'center',
        justifyContent: 'space-between',
        transform: `scale(${scale})`,
        flexShrink: 0,
      }}
    >
      {/* Theme Name */}
      <div
        style={{
          fontFamily: spec.font,
          fontSize: 34,
          fontWeight: 700,
          color: accent,
          letterSpacing: '-0.02em',
        }}
      >
        {spec.name}
      </div>

      {/* Artwork frame matching real PlayerStyle silhouette */}
      <div
        style={{
          width: width * 0.72,
          height: width * 0.72,
          borderRadius: spec.round ? '50%' : Math.min(34, spec.radius * 1.15),
          padding: spec.round ? 10 : 0,
          border: spec.round ? `3px solid ${accent}` : undefined,
          overflow: 'hidden',
          boxShadow: '0 16px 42px rgba(0,0,0,0.34)',
        }}
      >
        <img
          src={staticFile(`covers/${spec.cover}`)}
          alt={spec.name}
          style={{
            width: '100%',
            height: '100%',
            borderRadius: spec.round ? '50%' : Math.min(34, spec.radius * 1.15),
            objectFit: 'cover',
          }}
        />
      </div>

      {/* Progress & Controls */}
      <div style={{ width: '100%' }}>
        <div style={{ fontFamily: spec.font, fontSize: 21, fontWeight: 600, color: ink, textAlign: 'center' }}>
          Sonix Music
        </div>
        <div style={{ fontFamily: spec.font, fontSize: 15, color: secondary, textAlign: 'center', marginTop: 2 }}>
          {light ? 'Light Mode' : 'Dark Mode'}
        </div>
        <div style={{ height: 6, borderRadius: 4, background: surface, marginTop: 20, overflow: 'hidden' }}>
          <div style={{ width: '48%', height: '100%', background: accent, borderRadius: 4 }} />
        </div>
        <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'center', gap: 34, marginTop: 22 }}>
          <SkipIcon size={24} color={ink} back />
          <div
            style={{
              width: 72,
              height: 72,
              borderRadius: '50%',
              background: accent,
              display: 'flex',
              alignItems: 'center',
              justifyContent: 'center',
            }}
          >
            <PauseIcon size={30} color={light ? '#ffffff' : '#0c0a12'} />
          </div>
          <SkipIcon size={24} color={ink} />
        </div>
      </div>
    </div>
  );
};

export const Scene08Themes: React.FC<Props> = ({ beat, audio }) => {
  // 0..8.8: 19 Themes 3D Coverflow Carousel
  // 8.8..14.0: Light <-> Dark Mode dramatic diagonal wipe + toggle flip!
  const modePhase = beat >= 8.4;
  const enter = easeOutExpo(beat / 2.0);
  const flip = easeInOutCubic((beat - 10.6) / 1.5);
  const exit = easeInOutCubic((beat - 12.9) / 1.1);

  // Smooth scrolling through the real 19 themes
  const scrollPos = clamp((beat - 0.6) / 7.8) * 10.5;

  return (
    <div
      style={{
        position: 'absolute',
        inset: 0,
        background: modePhase ? '#f7f1f8' : `linear-gradient(155deg, ${COLORS.pink} 0%, #ffb5e0 55%, #f4c6ff 100%)`,
        overflow: 'hidden',
        opacity: 1 - exit * 0.9,
      }}
    >
      {/* PART A: 19 Themes 3D Coverflow */}
      {!modePhase && (
        <div
          style={{
            position: 'absolute',
            inset: 0,
            display: 'flex',
            flexDirection: 'column',
            alignItems: 'center',
            paddingTop: 72,
            perspective: 1600,
          }}
        >
          <div
            style={{
              fontFamily: 'SonixWide',
              fontSize: 132,
              lineHeight: 0.95,
              letterSpacing: '-0.04em',
              color: COLORS.ink,
              transform: `translateY(${(1 - enter) * -120}px)`,
            }}
          >
            19 Themes.
          </div>
          <div
            style={{
              marginTop: 14,
              fontFamily: 'SonixBody',
              fontSize: 30,
              fontWeight: 600,
              letterSpacing: '0.06em',
              color: 'rgba(16,12,24,0.72)',
            }}
          >
            Distinct palettes, typography & layouts — make it yours
          </div>

          <div
            style={{
              position: 'relative',
              width: 1920,
              height: 670,
              marginTop: 28,
              display: 'flex',
              alignItems: 'center',
              justifyContent: 'center',
              transformStyle: 'preserve-3d',
            }}
          >
            {THEMES.map((spec, idx) => {
              const d = idx - (2 + scrollPos);
              if (Math.abs(d) > 3.6) return null;
              const x = d * 435;
              const y = Math.abs(d) * Math.abs(d) * 26 + (1 - enter) * 260;
              const ry = -d * 14;
              const s = Math.max(0.76, 1 - Math.abs(d) * 0.08) * (1 + audio.pulse * 0.015);
              return (
                <div
                  key={spec.name}
                  style={{
                    position: 'absolute',
                    transform: `translate3d(${x}px, ${y}px, ${-Math.abs(d) * 90}px) rotateY(${ry}deg) rotateZ(${d * 1.8}deg)`,
                    zIndex: 100 - Math.round(Math.abs(d) * 10),
                  }}
                >
                  <ThemePhoneCard spec={spec} width={376} scale={s} />
                </div>
              );
            })}
          </div>
        </div>
      )}

      {/* PART B: Light <-> Dark Mode Clean Split Wipe */}
      {modePhase && (
        <>
          {/* Light Layer */}
          <div
            style={{
              position: 'absolute',
              inset: 0,
              background: '#f7f3fa',
              display: 'flex',
              alignItems: 'center',
              justifyContent: 'space-between',
              padding: '0 155px',
            }}
          >
            <div>
              <div
                style={{
                  fontFamily: 'SonixBody',
                  fontSize: 24,
                  fontWeight: 700,
                  letterSpacing: '0.18em',
                  textTransform: 'uppercase',
                  color: '#8721b6',
                  marginBottom: 16,
                }}
              >
                Every theme supports both
              </div>
              <div style={{ fontFamily: 'SonixHeavy', fontSize: 138, lineHeight: 0.96, color: COLORS.ink, letterSpacing: '-0.04em' }}>
                Light mode.
              </div>
              {/* Clean Pill Toggle */}
              <div
                style={{
                  marginTop: 48,
                  width: 210,
                  height: 104,
                  borderRadius: 99,
                  background: COLORS.ink,
                  padding: 12,
                  display: 'flex',
                  alignItems: 'center',
                }}
              >
                <div
                  style={{
                    width: 80,
                    height: 80,
                    borderRadius: '50%',
                    background: '#fff',
                    transform: `translateX(${lerp(0, 106, flip)}px)`,
                  }}
                />
              </div>
            </div>
            <ThemePhoneCard spec={THEMES[1]} light width={440} />
          </div>

          {/* Dark Layer clipping across smoothly */}
          <div
            style={{
              position: 'absolute',
              inset: 0,
              clipPath: `polygon(${(1 - flip) * 118}% 0, 100% 0, 100% 100%, ${(1 - flip) * 118 - 16}% 100%)`,
              background: '#130f1e',
              display: 'flex',
              alignItems: 'center',
              justifyContent: 'space-between',
              padding: '0 155px',
            }}
          >
            <div>
              <div
                style={{
                  fontFamily: 'SonixBody',
                  fontSize: 24,
                  fontWeight: 700,
                  letterSpacing: '0.18em',
                  textTransform: 'uppercase',
                  color: '#cd67ff',
                  marginBottom: 16,
                }}
              >
                Switch seamlessly
              </div>
              <div style={{ fontFamily: 'SonixHeavy', fontSize: 138, lineHeight: 0.96, color: COLORS.pink, letterSpacing: '-0.04em' }}>
                Dark mode.
              </div>
              <div
                style={{
                  marginTop: 48,
                  width: 210,
                  height: 104,
                  borderRadius: 99,
                  background: COLORS.pink,
                  padding: 12,
                  display: 'flex',
                  alignItems: 'center',
                }}
              >
                <div
                  style={{
                    width: 80,
                    height: 80,
                    borderRadius: '50%',
                    background: COLORS.ink,
                    transform: `translateX(${lerp(0, 106, flip)}px)`,
                  }}
                />
              </div>
            </div>
            <ThemePhoneCard spec={THEMES[1]} width={440} />
          </div>
        </>
      )}
    </div>
  );
};
