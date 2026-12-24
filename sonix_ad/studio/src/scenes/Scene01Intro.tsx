import React from 'react';
import { IconSymbol } from '../components/IconSymbol';
import { ArrowRightIcon, SearchIcon } from '../components/Icons';
import { COLORS } from '../data/brand';
import { clamp, easeInOutCubic, easeOutBack, easeOutExpo, FrameAudio, lerp } from '../data/utils';

interface Props {
  beat: number; // local beat 0..16
  audio: FrameAudio;
}

export const Scene01Intro: React.FC<Props> = ({ beat, audio }) => {
  const enter = easeOutBack(beat / 2.2, 1.8);
  const morph = easeInOutCubic((beat - 3.6) / 2.4);
  const exit = easeInOutCubic((beat - 14.3) / 1.7);

  // Expanding concentric rings on dark obsidian (like Apple Music pulse)
  const rings = Array.from({ length: 7 }, (_, i) => {
    const r = ((beat * 120 + i * 190) % 1350);
    const alpha = (1 - r / 1350) * (1 - morph * 0.72) * (0.28 + audio.bass * 0.34);
    return { r, alpha };
  });

  // Pill dimensions morph smoothly from circular/squircle badge into sleek glass search bar
  const pillW = lerp(290, 1260, morph);
  const pillH = lerp(290, 152, morph);
  const pillR = pillH / 2;

  // Typing "Blinding Lights" synced to beats 5.2 .. 9.6
  const queryFull = 'Blinding Lights';
  const typedCount = Math.floor(clamp((beat - 5.2) / 4.2) * (queryFull.length + 0.2));
  const typed = queryFull.slice(0, typedCount);
  const cursorOn = beat > 4.9 && beat < 11.4 && Math.floor(beat * 3.1) % 2 === 0;
  const placeholderOpacity = clamp(1 - (beat - 5.0) * 2.5) * clamp((beat - 4.0) * 1.4);

  // Submit button pop + press bounce right before drop
  const btnPop = easeOutBack((beat - 9.8) / 1.2, 2.1);
  const btnPress = beat > 11.4 ? 1 - 0.14 * Math.sin(clamp((beat - 11.4) / 0.85) * Math.PI) : 1;

  // Subtle floating 3D perspective tilt during search typing
  const rotY = Math.sin(beat * 0.42) * 5.5 * morph;
  const rotX = Math.cos(beat * 0.33) * 3.2 * morph;
  const scaleZoom = 1 + exit * 0.65;

  // Small brand tagline floating above morphing pill
  const tagIn = easeOutExpo((beat - 1.2) / 1.6) * (1 - exit);

  return (
    <div
      style={{
        position: 'absolute',
        inset: 0,
        display: 'flex',
        alignItems: 'center',
        justifyContent: 'center',
        perspective: 1400,
        overflow: 'hidden',
      }}
    >
      {/* Expanding sonic pulse rings */}
      {rings.map((ring, idx) => (
        <div
          key={idx}
          style={{
            position: 'absolute',
            width: ring.r * 1.65,
            height: ring.r * 1.65,
            borderRadius: '50%',
            border: `2px solid rgba(255, 86, 118, ${ring.alpha.toFixed(3)})`,
            pointerEvents: 'none',
          }}
        />
      ))}

      {/* Subtle radial core glow behind symbol */}
      <div
        style={{
          position: 'absolute',
          width: 780 + audio.bass * 180,
          height: 780 + audio.bass * 180,
          borderRadius: '50%',
          background:
            'radial-gradient(circle, rgba(255,59,71,0.34) 0%, rgba(255,120,185,0.14) 38%, rgba(9,7,14,0) 70%)',
          opacity: (1 - morph * 0.35) * (1 - exit),
          filter: 'blur(26px)',
        }}
      />

      {/* Minimal brand wordmark above pill */}
      <div
        style={{
          position: 'absolute',
          top: lerp(215, 290, morph),
          display: 'flex',
          alignItems: 'center',
          gap: 16,
          opacity: tagIn * (morph > 0.35 ? 1 : 0),
          transform: `translateY(${(1 - easeOutExpo((beat - 4.0) / 1.8)) * 28}px)`,
        }}
      >
        <IconSymbol size={34} gradient={[COLORS.red, COLORS.pink]} idSuffix="intro-mini" />
        <span
          style={{
            fontFamily: 'SonixHeavy',
            fontSize: 30,
            letterSpacing: '0.02em',
            color: 'rgba(255,248,240,0.88)',
          }}
        >
          Sonix Music
        </span>
      </div>

      {/* Main Hero Morph: Icon Symbol -> Floating 3D Search Pill */}
      <div
        style={{
          position: 'relative',
          width: pillW,
          height: pillH,
          borderRadius: pillR,
          background:
            morph < 0.08
              ? 'linear-gradient(135deg, rgba(255,66,78,0.96), rgba(255,159,212,0.92))'
              : `linear-gradient(135deg, rgba(28,22,38,${0.86}), rgba(18,14,26,${0.92}))`,
          border: `2px solid rgba(255, 255, 255, ${lerp(0.45, 0.22, morph)})`,
          boxShadow:
            morph < 0.2
              ? '0 28px 110px rgba(255,59,71,0.48), inset 0 2px 18px rgba(255,255,255,0.45)'
              : '0 40px 120px rgba(0,0,0,0.68), 0 0 80px rgba(255,59,71,0.22), inset 0 1px 0 rgba(255,255,255,0.18)',
          backdropFilter: 'blur(26px)',
          transform: `scale(${enter * (1 + audio.pulse * 0.025 * (1 - morph)) * scaleZoom}) rotateY(${rotY}deg) rotateX(${rotX}deg) rotate(${(1 - easeOutExpo(beat / 2.2)) * -18}deg)`,
          display: 'flex',
          alignItems: 'center',
          justifyContent: 'center',
          overflow: 'hidden',
        }}
      >
        {/* Inner sheen sweep */}
        <div
          style={{
            position: 'absolute',
            inset: 0,
            background: `linear-gradient(112deg, transparent ${lerp(-35, 110, (beat * 0.14) % 1)}%, rgba(255,255,255,0.14) ${lerp(-18, 128, (beat * 0.14) % 1)}%, transparent ${lerp(0, 145, (beat * 0.14) % 1)}%)`,
            pointerEvents: 'none',
          }}
        />

        {/* Icon Symbol (pure extracted mark from icon.jpg, NO box!) */}
        <div
          style={{
            position: 'absolute',
            opacity: 1 - clamp((morph - 0.18) / 0.45),
            transform: `scale(${lerp(1, 0.42, morph)})`,
            display: 'flex',
            alignItems: 'center',
            justifyContent: 'center',
          }}
        >
          <IconSymbol size={162} color="#ffffff" glow="rgba(255,255,255,0.35)" idSuffix="hero-intro" />
        </div>

        {/* Morphing left search magnifier */}
        <div
          style={{
            position: 'absolute',
            left: 52,
            opacity: clamp((morph - 0.3) / 0.5),
            transform: `scale(${lerp(0.5, 1, morph)})`,
            display: 'flex',
            alignItems: 'center',
          }}
        >
          <SearchIcon size={48} color={COLORS.pink} strokeWidth={2.7} />
        </div>

        {/* Placeholder prompt (reference Spotify 34s vibe) */}
        <div
          style={{
            position: 'absolute',
            left: 132,
            fontSize: 52,
            fontFamily: 'SonixBody',
            fontWeight: 500,
            color: 'rgba(255,248,240,0.42)',
            letterSpacing: '-0.02em',
            opacity: placeholderOpacity,
            whiteSpace: 'nowrap',
          }}
        >
          What do you want to hear?
        </div>

        {/* Live typed song query */}
        {beat > 5.0 && (
          <div
            style={{
              position: 'absolute',
              left: 132,
              display: 'flex',
              alignItems: 'center',
              fontSize: 64,
              fontFamily: 'SonixHeavy',
              color: COLORS.white,
              letterSpacing: '-0.03em',
              whiteSpace: 'nowrap',
            }}
          >
            <span>{typed}</span>
            {cursorOn && (
              <span
                style={{
                  display: 'inline-block',
                  width: 5,
                  height: 70,
                  marginLeft: 6,
                  borderRadius: 3,
                  background: `linear-gradient(180deg, ${COLORS.coral}, ${COLORS.pink})`,
                  boxShadow: '0 0 18px rgba(255,159,212,0.75)',
                }}
              />
            )}
          </div>
        )}

        {/* Right circular submit trigger */}
        <div
          style={{
            position: 'absolute',
            right: 22,
            width: 108,
            height: 108,
            borderRadius: '50%',
            background: `linear-gradient(135deg, ${COLORS.red}, ${COLORS.pink})`,
            display: 'flex',
            alignItems: 'center',
            justifyContent: 'center',
            transform: `scale(${btnPop * btnPress})`,
            boxShadow: '0 10px 36px rgba(255,59,71,0.52)',
            opacity: clamp(btnPop * 1.4),
          }}
        >
          <ArrowRightIcon size={48} color={COLORS.ink} strokeWidth={3.1} />
        </div>
      </div>

      {/* Subtle caption underneath */}
      <div
        style={{
          position: 'absolute',
          bottom: 245,
          opacity: easeOutExpo((beat - 4.8) / 1.5) * (1 - exit),
          fontSize: 32,
          fontFamily: 'SonixBody',
          fontWeight: 500,
          letterSpacing: '0.14em',
          textTransform: 'uppercase',
          color: 'rgba(255,190,210,0.72)',
        }}
      >
        Search millions of songs instantly
      </div>

      {/* Iris burst into DROP! */}
      {exit > 0 && (
        <div
          style={{
            position: 'absolute',
            width: 2800 * exit,
            height: 2800 * exit,
            borderRadius: '50%',
            background: `radial-gradient(circle, ${COLORS.red} 0%, #c91d42 70%, #831135 100%)`,
            pointerEvents: 'none',
          }}
        />
      )}
    </div>
  );
};
