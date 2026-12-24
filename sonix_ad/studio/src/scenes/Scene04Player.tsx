import React from 'react';
import { staticFile } from 'remotion';
import { IconSymbol } from '../components/IconSymbol';
import { HeartIcon, PauseIcon, SkipIcon, WaveBars } from '../components/Icons';
import { COLORS } from '../data/brand';
import { clamp, easeInOutCubic, easeOutBack, easeOutExpo, FrameAudio, lerp } from '../data/utils';

interface Props {
  beat: number; // local 0..20
  audio: FrameAudio;
}

export const Scene04Player: React.FC<Props> = ({ beat, audio }) => {
  const enter = easeOutExpo(beat / 2.8);
  const vinylSlide = easeOutBack((beat - 1.2) / 3.0, 1.3);
  const exit = easeInOutCubic((beat - 18.2) / 1.8);
  const liked = beat > 9.5;
  const heartPop = liked ? easeOutBack((beat - 9.5) / 1.1, 2.2) : 1;
  const songProgress = clamp(0.06 + beat * 0.0082);
  const secNow = Math.floor(10 + beat * 0.35);
  const secStr = `0:${secNow < 10 ? '0' : ''}${secNow}`;

  const tiltY = lerp(18, -6, enter) + Math.sin(beat * 0.35) * 2.5;
  const tiltX = Math.cos(beat * 0.28) * 2.2;

  return (
    <div
      style={{
        position: 'absolute',
        inset: 0,
        display: 'flex',
        alignItems: 'center',
        justifyContent: 'center',
        perspective: 1600,
        overflow: 'hidden',
      }}
    >
      {/* Subtle concentric vinyl acoustic arcs */}
      {Array.from({ length: 6 }, (_, i) => (
        <div
          key={i}
          style={{
            position: 'absolute',
            left: 560,
            top: 540,
            width: 660 + i * 130 + audio.bass * 24,
            height: 660 + i * 130 + audio.bass * 24,
            transform: 'translate(-50%, -50%)',
            borderRadius: '50%',
            border: `1.5px solid rgba(255, 195, 220, ${(0.22 - i * 0.03).toFixed(3)})`,
            opacity: 1 - exit,
            pointerEvents: 'none',
          }}
        />
      ))}

      {/* Main Layout Container */}
      <div
        style={{
          position: 'relative',
          width: 1660,
          height: 760,
          display: 'flex',
          alignItems: 'center',
          justifyContent: 'space-between',
          transform: `translateY(${(1 - enter) * 90 - exit * 960}px)`,
          opacity: 1 - exit * 0.9,
        }}
      >
        {/* LEFT: Album Artwork + Spinning Vinyl Record sliding out */}
        <div style={{ position: 'relative', width: 780, height: 640 }}>
          {/* Vinyl Disc */}
          <div
            style={{
              position: 'absolute',
              left: lerp(70, 290, vinylSlide),
              top: 20,
              width: 600,
              height: 600,
              borderRadius: '50%',
              background:
                'repeating-radial-gradient(circle at 50% 50%, #09080d 0px, #09080d 4px, #1e1b26 5px, #09080d 6.5px)',
              boxShadow: '0 36px 90px rgba(0,0,0,0.68)',
              transform: `rotate(${beat * 26}deg) scale(${1 + audio.pulse * 0.022})`,
              display: 'flex',
              alignItems: 'center',
              justifyContent: 'center',
            }}
          >
            {/* Conic light reflection sheen */}
            <div
              style={{
                position: 'absolute',
                inset: 0,
                borderRadius: '50%',
                background:
                  'conic-gradient(from 15deg, transparent 0deg, rgba(255,255,255,0.18) 38deg, transparent 78deg, transparent 180deg, rgba(255,255,255,0.14) 216deg, transparent 256deg)',
                pointerEvents: 'none',
              }}
            />
            {/* Center Record Label featuring exact extracted icon.jpg symbol */}
            <div
              style={{
                width: 214,
                height: 214,
                borderRadius: '50%',
                background: `linear-gradient(135deg, ${COLORS.red}, #b81d4e)`,
                border: '6px solid #16111c',
                display: 'flex',
                alignItems: 'center',
                justifyContent: 'center',
                position: 'relative',
              }}
            >
              <IconSymbol size={96} color="#ffffff" idSuffix="vinyl-label" />
              <div
                style={{
                  position: 'absolute',
                  width: 18,
                  height: 18,
                  borderRadius: '50%',
                  background: '#09070e',
                  border: '2px solid rgba(255,255,255,0.55)',
                }}
              />
            </div>
          </div>

          {/* Album Art Sleeve */}
          <div
            style={{
              position: 'absolute',
              left: 0,
              top: 10,
              width: 620,
              height: 620,
              borderRadius: 36,
              overflow: 'hidden',
              transform: `rotate(${lerp(-9, -3.5, enter)}deg) scale(${1 + audio.pulse * 0.018})`,
              boxShadow: '0 44px 120px rgba(0,0,0,0.72), 0 0 60px rgba(255,59,71,0.22)',
              border: '2px solid rgba(255,255,255,0.22)',
            }}
          >
            <img
              src={staticFile('covers/c0.jpg')}
              alt="Blinding Lights"
              style={{ width: '100%', height: '100%', objectFit: 'cover' }}
            />
          </div>
        </div>

        {/* RIGHT: 3D Glassmorphic Now Playing Card */}
        <div
          style={{
            width: 816,
            padding: '50px 54px 46px',
            borderRadius: 50,
            background: 'linear-gradient(145deg, rgba(20,14,28,0.82), rgba(11,8,17,0.88))',
            border: '2px solid rgba(255,255,255,0.18)',
            boxShadow: '0 50px 140px rgba(0,0,0,0.64), inset 0 1px 0 rgba(255,255,255,0.22)',
            backdropFilter: 'blur(34px)',
            transform: `translateX(${(1 - enter) * 240}px) rotateY(${tiltY}deg) rotateX(${tiltX}deg)`,
          }}
        >
          {/* Header: Brand + Quality Pill + Wave */}
          <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', marginBottom: 42 }}>
            <div style={{ display: 'flex', alignItems: 'center', gap: 14 }}>
              <IconSymbol size={42} gradient={[COLORS.red, COLORS.pink]} idSuffix="player-head" />
              <span style={{ fontFamily: 'SonixHeavy', fontSize: 32, color: COLORS.white, letterSpacing: '-0.02em' }}>
                Sonix Music
              </span>
            </div>
            <div style={{ display: 'flex', alignItems: 'center', gap: 16 }}>
              <span
                style={{
                  fontFamily: 'SonixBody',
                  fontSize: 18,
                  fontWeight: 700,
                  letterSpacing: '0.08em',
                  color: COLORS.pink,
                  padding: '6px 14px',
                  borderRadius: 99,
                  background: 'rgba(255,159,212,0.16)',
                  border: '1px solid rgba(255,159,212,0.34)',
                }}
              >
                320 kbps
              </span>
              <WaveBars bars={audio.bars.slice(0, 7)} height={36} width={76} color={COLORS.pink} gap={5} />
            </div>
          </div>

          {/* Adaptive Palette Tag */}
          <div
            style={{
              fontFamily: 'SonixBody',
              fontSize: 21,
              fontWeight: 600,
              letterSpacing: '0.14em',
              textTransform: 'uppercase',
              color: 'rgba(255,196,216,0.72)',
              marginBottom: 10,
            }}
          >
            Dynamic Artwork Colors
          </div>

          {/* Track Title + Heart */}
          <div style={{ display: 'flex', alignItems: 'flex-start', justifyContent: 'space-between', gap: 16 }}>
            <div>
              <div
                style={{
                  fontFamily: 'SonixHeavy',
                  fontSize: 68,
                  color: COLORS.white,
                  letterSpacing: '-0.04em',
                  lineHeight: 1.04,
                  whiteSpace: 'nowrap',
                }}
              >
                Blinding Lights
              </div>
              <div
                style={{
                  fontFamily: 'SonixBody',
                  fontSize: 38,
                  fontWeight: 500,
                  color: 'rgba(255,212,226,0.82)',
                  marginTop: 8,
                }}
              >
                The Weeknd · After Hours
              </div>
            </div>
            <div style={{ transform: `scale(${heartPop})`, marginTop: 18 }}>
              <HeartIcon size={50} color={liked ? COLORS.red : 'rgba(255,255,255,0.62)'} filled={liked} />
            </div>
          </div>

          {/* Timeline Scrubber */}
          <div style={{ marginTop: 52 }}>
            <div
              style={{
                position: 'relative',
                height: 10,
                borderRadius: 6,
                background: 'rgba(255,255,255,0.16)',
              }}
            >
              <div
                style={{
                  height: '100%',
                  width: `${songProgress * 100}%`,
                  borderRadius: 6,
                  background: `linear-gradient(90deg, ${COLORS.red}, ${COLORS.pink})`,
                  boxShadow: '0 0 22px rgba(255,159,212,0.55)',
                }}
              />
              <div
                style={{
                  position: 'absolute',
                  left: `${songProgress * 100}%`,
                  top: '50%',
                  width: 24,
                  height: 24,
                  borderRadius: '50%',
                  background: COLORS.white,
                  transform: 'translate(-50%, -50%)',
                  boxShadow: '0 0 20px rgba(255,255,255,0.7)',
                }}
              />
            </div>
            <div
              style={{
                display: 'flex',
                justifyContent: 'space-between',
                marginTop: 14,
                fontFamily: 'SonixBody',
                fontSize: 24,
                color: 'rgba(255,248,240,0.65)',
              }}
            >
              <span>{secStr}</span>
              <span>3:20</span>
            </div>
          </div>

          {/* Transport Controls */}
          <div
            style={{
              marginTop: 34,
              display: 'flex',
              alignItems: 'center',
              justifyContent: 'center',
              gap: 72,
            }}
          >
            <SkipIcon size={50} color="rgba(255,248,240,0.88)" back />
            <div
              style={{
                width: 128,
                height: 128,
                borderRadius: '50%',
                background: `linear-gradient(135deg, ${COLORS.pink}, ${COLORS.white})`,
                display: 'flex',
                alignItems: 'center',
                justifyContent: 'center',
                transform: `scale(${1 + audio.pulse * 0.05})`,
                boxShadow: '0 18px 56px rgba(255,159,212,0.44)',
              }}
            >
              <PauseIcon size={56} color={COLORS.ink} />
            </div>
            <SkipIcon size={50} color="rgba(255,248,240,0.88)" />
          </div>
        </div>
      </div>
    </div>
  );
};
