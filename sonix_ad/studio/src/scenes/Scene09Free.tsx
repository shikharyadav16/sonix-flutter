import React from 'react';
import { SparkleIcon } from '../components/Icons';
import { COLORS } from '../data/brand';
import { clamp, easeInOutCubic, easeOutBack, easeOutExpo, FrameAudio } from '../data/utils';

interface Props {
  beat: number; // local 0..14 — CHORUS DROP! ("Ooh, I'm blinded by the lights!")
  audio: FrameAudio;
}

export const Scene09Free: React.FC<Props> = ({ beat, audio }) => {
  // Phase 1 (0..4.5): "$10.99/mo" / "$9.99/mo" pills struck through and dropped!
  // Phase 2 (4.5..14): EXPLOSION -> "100% FREE." + No Ads / No Subscription / No Account Needed
  const phase2 = beat >= 4.2;
  const flash = easeOutExpo((beat - 4.2) / 1.4);
  const freePop = easeOutBack((beat - 4.4) / 1.4, 1.9);
  const strike = easeOutExpo((beat - 1.6) / 1.2);
  const exit = easeInOutCubic((beat - 12.6) / 1.4);

  const pills = ['No Ads', 'No Subscription', 'No Account Needed'];

  return (
    <div
      style={{
        position: 'absolute',
        inset: 0,
        background: phase2
          ? `radial-gradient(circle at 50% 48%, #ff4552 0%, #c81b44 65%, #7c1030 100%)`
          : COLORS.ink,
        overflow: 'hidden',
        opacity: 1 - exit * 0.9,
      }}
    >
      {/* Background kinetic outlined "100%" rows (Phase 1) */}
      {!phase2 && (
        <div
          style={{
            position: 'absolute',
            inset: 0,
            display: 'flex',
            flexDirection: 'column',
            alignItems: 'center',
            justifyContent: 'center',
          }}
        >
          <div style={{ display: 'flex', gap: 48, marginBottom: 46 }}>
            {['$10.99 / mo', '$9.99 / mo', '$16.99 / mo'].map((price, idx) => {
              const pIn = easeOutBack((beat - idx * 0.35) / 1.2, 1.6);
              return (
                <div
                  key={price}
                  style={{
                    position: 'relative',
                    padding: '28px 46px',
                    borderRadius: 30,
                    background: 'rgba(255,255,255,0.08)',
                    border: '2px solid rgba(255,255,255,0.18)',
                    fontFamily: 'SonixHeavy',
                    fontSize: 54,
                    color: 'rgba(255,248,240,0.6)',
                    transform: `scale(${pIn}) rotate(${(idx - 1) * 4}deg)`,
                  }}
                >
                  {price}
                  {/* Animated red slash across every subscription price */}
                  <div
                    style={{
                      position: 'absolute',
                      left: -12,
                      top: '50%',
                      width: `calc(${strike * 100}% + 24px)`,
                      height: 11,
                      borderRadius: 6,
                      background: COLORS.red,
                      transform: 'translateY(-50%) rotate(-9deg)',
                      boxShadow: '0 0 24px rgba(255,59,71,0.85)',
                    }}
                  />
                </div>
              );
            })}
          </div>
          <div
            style={{
              fontFamily: 'SonixWide',
              fontSize: 124,
              color: COLORS.white,
              letterSpacing: '-0.04em',
              opacity: easeOutExpo((beat - 1.2) / 1.3),
            }}
          >
            Forget paying monthly.
          </div>
        </div>
      )}

      {/* Expanding crimson shockwave into Phase 2 */}
      {phase2 && (
        <>
          {Array.from({ length: 4 }, (_, i) => {
            const r = clamp((beat - 4.2 - i * 0.45) / 3.0);
            return (
              <div
                key={i}
                style={{
                  position: 'absolute',
                  left: '50%',
                  top: '50%',
                  width: 340 + r * 2100,
                  height: 340 + r * 2100,
                  borderRadius: '50%',
                  border: `3px solid rgba(255,214,230,${(1 - r) * 0.45})`,
                  transform: 'translate(-50%, -50%)',
                  pointerEvents: 'none',
                }}
              />
            );
          })}

          {/* Orbiting Sparkles */}
          <div
            style={{
              position: 'absolute',
              right: 170,
              top: 155,
              transform: `scale(${freePop}) rotate(${beat * 28}deg)`,
            }}
          >
            <SparkleIcon size={118} color={COLORS.pink} />
          </div>
          <div
            style={{
              position: 'absolute',
              left: 160,
              bottom: 165,
              transform: `scale(${freePop}) rotate(${-beat * 22}deg)`,
            }}
          >
            <SparkleIcon size={92} color={COLORS.white} />
          </div>

          {/* Subtle kinetic background watermark */}
          <div
            style={{
              position: 'absolute',
              inset: 0,
              display: 'flex',
              flexDirection: 'column',
              alignItems: 'center',
              justifyContent: 'center',
              opacity: 0.08,
              pointerEvents: 'none',
              transform: `translateY(${Math.sin(beat * 0.5) * 28}px)`,
            }}
          >
            {[0, 1, 2].map((row) => (
              <div
                key={row}
                style={{
                  fontFamily: 'SonixWide',
                  fontSize: 290,
                  lineHeight: 0.88,
                  letterSpacing: '-0.05em',
                  color: 'transparent',
                  WebkitTextStroke: '3px #ffffff',
                  whiteSpace: 'nowrap',
                  transform: `translateX(${(row % 2 === 0 ? 1 : -1) * (beat * 30 - 160)}px)`,
                }}
              >
                FREE · 100% · FREE · 100%
              </div>
            ))}
          </div>

          {/* Center Hero Statement */}
          <div
            style={{
              position: 'absolute',
              inset: 0,
              display: 'flex',
              flexDirection: 'column',
              alignItems: 'center',
              justifyContent: 'center',
              transform: `scale(${freePop * (1 + audio.pulse * 0.04)})`,
            }}
          >
            <div
              style={{
                fontFamily: 'SonixBody',
                fontSize: 30,
                fontWeight: 700,
                letterSpacing: '0.24em',
                textTransform: 'uppercase',
                color: 'rgba(255,240,245,0.88)',
                marginBottom: 16,
              }}
            >
              Every single feature · Zero cost
            </div>
            <div
              style={{
                fontFamily: 'SonixWide',
                fontSize: 204,
                lineHeight: 0.94,
                letterSpacing: '-0.05em',
                color: COLORS.white,
                textShadow: '0 24px 90px rgba(0,0,0,0.34)',
              }}
            >
              100% Free.
            </div>
            {/* Sweeping white kinetic underline */}
            <div
              style={{
                marginTop: 18,
                width: 1120 * easeOutExpo((beat - 5.2) / 1.5),
                height: 16,
                borderRadius: 9,
                background: COLORS.ink,
              }}
            />

            {/* Trust pills */}
            <div style={{ display: 'flex', gap: 24, marginTop: 52 }}>
              {pills.map((label, i) => {
                const pIn = easeOutBack((beat - 5.8 - i * 0.45) / 1.1, 1.9);
                return (
                  <div
                    key={label}
                    style={{
                      padding: '18px 38px',
                      borderRadius: 99,
                      background: COLORS.ink,
                      color: COLORS.pink,
                      fontFamily: 'SonixHeavy',
                      fontSize: 32,
                      boxShadow: '0 16px 40px rgba(0,0,0,0.32)',
                      transform: `scale(${pIn})`,
                    }}
                  >
                    {label}
                  </div>
                );
              })}
            </div>
          </div>

          {/* Crisp bright flash on beat 4.2 */}
          {flash < 0.7 && (
            <div
              style={{
                position: 'absolute',
                inset: 0,
                background: `rgba(255,248,240,${(1 - flash / 0.7) * 0.5})`,
                pointerEvents: 'none',
              }}
            />
          )}
        </>
      )}
    </div>
  );
};
