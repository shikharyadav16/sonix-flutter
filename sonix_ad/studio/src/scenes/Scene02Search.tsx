import React from 'react';
import { staticFile } from 'remotion';
import { PlayIcon, WaveBars } from '../components/Icons';
import { COLORS, COVERS } from '../data/brand';
import { clamp, easeInOutCubic, easeOutBack, easeOutExpo, FrameAudio } from '../data/utils';

interface Props {
  beat: number; // local 0..12
  audio: FrameAudio;
}

const ROW_INDICES = [3, 9, 8, 0, 1, 2, 4]; // center idx 3 = Blinding Lights (c0.jpg)!

export const Scene02Search: React.FC<Props> = ({ beat, audio }) => {
  const spread = easeInOutCubic((beat - 8.2) / 3.4);
  const heroIn = easeOutBack((beat - 0.9) / 1.8, 1.55);
  const isPlaying = beat > 4.2;
  const ripple = clamp((beat - 4.2) / 2.2);

  return (
    <div
      style={{
        position: 'absolute',
        inset: 0,
        background: `radial-gradient(circle at 50% 45%, #ff474d 0%, #d4203e 56%, #7d112d 100%)`,
        overflow: 'hidden',
        perspective: 1500,
      }}
    >
      {/* Sweeping neon motion splines (Spotify 34s signature!) */}
      <svg
        width={1920}
        height={1080}
        viewBox="0 0 1920 1080"
        style={{ position: 'absolute', inset: 0, opacity: 0.42 }}
      >
        <path
          d={`M -120 ${260 + Math.sin(beat * 0.4) * 50} C 480 ${40}, 1220 ${980}, 2060 ${320 + Math.cos(beat * 0.4) * 40}`}
          stroke={COLORS.pink}
          strokeWidth={6}
          fill="none"
          strokeDasharray="2400"
          strokeDashoffset={2400 * (1 - clamp(beat / 6))}
        />
        <path
          d={`M -120 ${840 - Math.sin(beat * 0.35) * 45} C 560 ${1060}, 1360 ${80}, 2060 ${760}`}
          stroke="rgba(255,248,240,0.65)"
          strokeWidth={3}
          fill="none"
          strokeDasharray="2400"
          strokeDashoffset={2400 * (1 - clamp((beat - 0.8) / 5.5))}
        />
      </svg>

      {/* Stacked Search Result Cards */}
      <div
        style={{
          position: 'absolute',
          inset: 0,
          display: 'flex',
          alignItems: 'center',
          justifyContent: 'center',
          transform: `rotateX(${lerpRot(4, 0, spread)}deg) rotateZ(${lerpRot(-2.4, 0, easeOutExpo(beat / 4))}deg)`,
          transformStyle: 'preserve-3d',
        }}
      >
        {ROW_INDICES.map((coverIdx, slot) => {
          const offset = slot - 3;
          if (offset === 0) return null;
          const item = COVERS[coverIdx];
          const slide = easeOutExpo((beat - slot * 0.22) / 2.2);
          const y = offset * 176 + (1 - slide) * 520 + Math.sign(offset) * spread * 660;
          const x = (1 - slide) * -220;
          const rot = (1 - slide) * -4.5;
          const opacity = clamp(1 - Math.abs(offset) * 0.14) * (1 - spread);

          return (
            <div
              key={item.file}
              style={{
                position: 'absolute',
                width: 1240,
                height: 150,
                borderRadius: 34,
                background: 'rgba(130, 14, 34, 0.42)',
                border: '1.5px solid rgba(255,200,205,0.22)',
                backdropFilter: 'blur(12px)',
                display: 'flex',
                alignItems: 'center',
                padding: '0 36px 0 22px',
                gap: 32,
                transform: `translate(${x}px, ${y}px) rotate(${rot}deg) scale(${0.95 - Math.abs(offset) * 0.03})`,
                opacity,
              }}
            >
              <img
                src={staticFile(`covers/${item.file}`)}
                alt={item.title}
                style={{ width: 108, height: 108, borderRadius: 18, objectFit: 'cover', flexShrink: 0 }}
              />
              <div style={{ flex: 1, overflow: 'hidden' }}>
                <div
                  style={{
                    fontFamily: 'SonixHeavy',
                    fontSize: 48,
                    color: 'rgba(255,222,225,0.9)',
                    letterSpacing: '-0.025em',
                    whiteSpace: 'nowrap',
                    overflow: 'hidden',
                    textOverflow: 'ellipsis',
                  }}
                >
                  {item.title}
                </div>
                <div
                  style={{
                    fontFamily: 'SonixBody',
                    fontSize: 26,
                    color: 'rgba(255,195,205,0.68)',
                  }}
                >
                  {item.artist}
                </div>
              </div>
              <WaveBars
                bars={audio.bars.slice(0, 8)}
                height={52}
                width={116}
                color="rgba(255,190,198,0.45)"
                gap={7}
              />
            </div>
          );
        })}

        {/* HERO RESULT: Blinding Lights */}
        <div
          style={{
            position: 'absolute',
            width: 1420,
            height: 214,
            borderRadius: 46,
            background: 'linear-gradient(135deg, #100c19 0%, #1b1326 100%)',
            border: '2px solid rgba(255,255,255,0.2)',
            boxShadow: '0 45px 130px rgba(0,0,0,0.62), 0 0 80px rgba(255,159,212,0.24)',
            display: 'flex',
            alignItems: 'center',
            padding: '0 44px 0 32px',
            gap: 38,
            transform: `translateY(${(1 - heroIn) * 480}px) scale(${heroIn * (1 + audio.pulse * 0.025) * (1 - spread * 0.3)})`,
            opacity: 1 - clamp((spread - 0.55) / 0.45),
          }}
        >
          <img
            src={staticFile('covers/c0.jpg')}
            alt="Blinding Lights"
            style={{
              width: 158,
              height: 158,
              borderRadius: 24,
              objectFit: 'cover',
              boxShadow: '0 14px 40px rgba(0,0,0,0.55)',
              flexShrink: 0,
            }}
          />
          <div style={{ flex: 1 }}>
            <div style={{ display: 'flex', alignItems: 'center', gap: 14, marginBottom: 4 }}>
              <span
                style={{
                  fontSize: 18,
                  fontFamily: 'SonixBody',
                  fontWeight: 700,
                  letterSpacing: '0.14em',
                  textTransform: 'uppercase',
                  color: COLORS.ink,
                  background: COLORS.pink,
                  padding: '4px 14px',
                  borderRadius: 99,
                }}
              >
                Top Result
              </span>
              <span
                style={{
                  fontSize: 20,
                  fontFamily: 'SonixBody',
                  color: 'rgba(255,248,240,0.55)',
                }}
              >
                3:20 · After Hours
              </span>
            </div>
            <div
              style={{
                fontFamily: 'SonixHeavy',
                fontSize: 76,
                color: COLORS.white,
                letterSpacing: '-0.035em',
                lineHeight: 1.04,
              }}
            >
              Blinding Lights
            </div>
            <div
              style={{
                fontFamily: 'SonixBody',
                fontSize: 34,
                fontWeight: 500,
                color: COLORS.pink,
                marginTop: 2,
              }}
            >
              The Weeknd
            </div>
          </div>

          {/* Play / Live EQ button */}
          <div
            style={{
              position: 'relative',
              width: 132,
              height: 132,
              borderRadius: '50%',
              background: `linear-gradient(135deg, ${COLORS.pink}, ${COLORS.white})`,
              display: 'flex',
              alignItems: 'center',
              justifyContent: 'center',
              flexShrink: 0,
              boxShadow: '0 14px 42px rgba(255,159,212,0.45)',
            }}
          >
            {isPlaying && ripple < 1 && (
              <div
                style={{
                  position: 'absolute',
                  width: 132 + ripple * 200,
                  height: 132 + ripple * 200,
                  borderRadius: '50%',
                  border: `4px solid rgba(255,255,255,${(1 - ripple).toFixed(3)})`,
                  pointerEvents: 'none',
                }}
              />
            )}
            {isPlaying ? (
              <WaveBars bars={audio.bars.slice(0, 5)} height={62} width={66} color={COLORS.ink} gap={6} minFrac={0.22} />
            ) : (
              <div style={{ marginLeft: 8 }}>
                <PlayIcon size={58} color={COLORS.ink} />
              </div>
            )}
          </div>
        </div>
      </div>

      {/* Expand dark circle transition into Collage */}
      {spread > 0 && (
        <div
          style={{
            position: 'absolute',
            left: '50%',
            top: '50%',
            width: 2400 * spread,
            height: 2400 * spread,
            transform: 'translate(-50%, -50%)',
            borderRadius: '50%',
            background: COLORS.ink,
            display: 'flex',
            alignItems: 'center',
            justifyContent: 'center',
            pointerEvents: 'none',
          }}
        />
      )}

      {/* Persistent artwork transitioning cleanly into Scene 3 */}
      {spread > 0.05 && (
        <img
          src={staticFile('covers/c0.jpg')}
          alt=""
          style={{
            position: 'absolute',
            left: '50%',
            top: '50%',
            width: 160 + spread * 260,
            height: 160 + spread * 260,
            borderRadius: 28,
            objectFit: 'cover',
            transform: `translate(-50%, -50%) rotate(${-spread * 7}deg)`,
            boxShadow: '0 32px 100px rgba(0,0,0,0.65)',
          }}
        />
      )}
    </div>
  );
};

function lerpRot(a: number, b: number, t: number) {
  return a + (b - a) * t;
}
