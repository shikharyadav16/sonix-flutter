import React from 'react';
import { staticFile } from 'remotion';
import { CheckIcon, DownloadIcon } from '../components/Icons';
import { COLORS, COVERS } from '../data/brand';
import { clamp, easeInOutCubic, easeOutBack, easeOutExpo, FrameAudio } from '../data/utils';

interface Props {
  beat: number; // local 0..12
  audio: FrameAudio;
}

const PLAYLIST_TRACKS = [COVERS[0], COVERS[3], COVERS[5]];
const HI_COVERS = COVERS.filter((c) => c.lang === 'hi').slice(0, 7);
const EN_COVERS = COVERS.filter((c) => c.lang === 'en').slice(1, 8);

export const Scene10Library: React.FC<Props> = ({ beat, audio }) => {
  const enter = easeOutExpo(beat / 2.2);
  const exit = easeInOutCubic((beat - 10.6) / 1.4);
  const dlProg = easeInOutCubic(clamp((beat - 0.8) / 4.2));
  const dlDone = beat > 5.1;
  const donePop = easeOutBack((beat - 5.1) / 1.1, 2.0);
  const circumference = 2 * Math.PI * 82;

  return (
    <div
      style={{
        position: 'absolute',
        inset: 0,
        background: '#0c0914',
        padding: '62px 88px',
        display: 'flex',
        flexDirection: 'column',
        justifyContent: 'space-between',
        overflow: 'hidden',
        opacity: 1 - exit * 0.9,
      }}
    >
      {/* Top 2 Feature Cards */}
      <div style={{ display: 'flex', gap: 38, flex: 1, maxHeight: 590 }}>
        {/* CARD 1: Offline Downloads (320 kbps) */}
        <div
          style={{
            flex: 1,
            borderRadius: 44,
            background: 'linear-gradient(145deg, #1b152a, #120e1c)',
            border: '2px solid rgba(255,159,212,0.22)',
            padding: '48px 54px',
            display: 'flex',
            alignItems: 'center',
            gap: 48,
            transform: `translateY(${(1 - enter) * 140}px)`,
            boxShadow: '0 32px 88px rgba(0,0,0,0.45)',
          }}
        >
          {/* Animated Ring */}
          <div style={{ position: 'relative', width: 204, height: 204, flexShrink: 0 }}>
            <svg width={204} height={204} viewBox="0 0 204 204">
              <circle cx={102} cy={102} r={82} fill="#272038" />
              <circle
                cx={102}
                cy={102}
                r={82}
                fill="none"
                stroke={COLORS.pink}
                strokeWidth={16}
                strokeLinecap="round"
                strokeDasharray={circumference}
                strokeDashoffset={circumference * (1 - dlProg)}
                transform="rotate(-90 102 102)"
              />
            </svg>
            <div
              style={{
                position: 'absolute',
                inset: 0,
                display: 'flex',
                alignItems: 'center',
                justifyContent: 'center',
                transform: `scale(${dlDone ? donePop : 1})`,
              }}
            >
              {dlDone ? (
                <div
                  style={{
                    width: 146,
                    height: 146,
                    borderRadius: '50%',
                    background: COLORS.pink,
                    display: 'flex',
                    alignItems: 'center',
                    justifyContent: 'center',
                  }}
                >
                  <CheckIcon size={76} color={COLORS.ink} strokeWidth={4} />
                </div>
              ) : (
                <DownloadIcon size={70} color={COLORS.pink} strokeWidth={3} />
              )}
            </div>
          </div>

          <div>
            <div
              style={{
                fontFamily: 'SonixBody',
                fontSize: 21,
                fontWeight: 700,
                letterSpacing: '0.16em',
                textTransform: 'uppercase',
                color: COLORS.pink,
                marginBottom: 12,
              }}
            >
              {dlDone ? 'Saved Offline' : `${Math.round(dlProg * 100)}% Downloading`}
            </div>
            <div style={{ fontFamily: 'SonixHeavy', fontSize: 64, lineHeight: 1.0, color: COLORS.white, letterSpacing: '-0.035em' }}>
              {dlDone ? 'Listen offline.' : 'Save in 320 kbps.'}
            </div>
            <div style={{ marginTop: 18, fontFamily: 'SonixBody', fontSize: 27, lineHeight: 1.35, color: 'rgba(255,248,240,0.68)' }}>
              Auto-scans your device music library plus direct high-quality downloads.
            </div>
          </div>
        </div>

        {/* CARD 2: Custom Playlists & Sleep Timer */}
        <div
          style={{
            flex: 1,
            borderRadius: 44,
            background: '#fff6ee',
            padding: '38px 46px 34px',
            display: 'flex',
            flexDirection: 'column',
            justifyContent: 'space-between',
            transform: `translateY(${(1 - easeOutExpo((beat - 0.6) / 2.2)) * 160}px)`,
          }}
        >
          <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
            <div>
              <div style={{ fontFamily: 'SonixHeavy', fontSize: 52, color: COLORS.ink, letterSpacing: '-0.03em' }}>
                Your playlists.
              </div>
              <div style={{ fontFamily: 'SonixBody', fontSize: 24, color: 'rgba(16,12,24,0.65)' }}>
                Liked songs · Reorderable Up Next
              </div>
            </div>
            {/* Sleep Timer Mini Pill */}
            <div
              style={{
                padding: '12px 22px',
                borderRadius: 99,
                background: COLORS.ink,
                color: COLORS.pink,
                fontFamily: 'SonixHeavy',
                fontSize: 22,
              }}
            >
              Sleep · 30m
            </div>
          </div>

          <div style={{ display: 'flex', flexDirection: 'column', gap: 14, marginTop: 22 }}>
            {PLAYLIST_TRACKS.map((t, i) => {
              const pop = easeOutBack((beat - 1.4 - i * 0.9) / 1.2, 1.7);
              return (
                <div
                  key={t.file}
                  style={{
                    display: 'flex',
                    alignItems: 'center',
                    gap: 20,
                    padding: '12px 20px 12px 12px',
                    borderRadius: 22,
                    background: COLORS.ink,
                    transform: `scale(${pop})`,
                    opacity: clamp(pop * 1.4),
                  }}
                >
                  <img
                    src={staticFile(`covers/${t.file}`)}
                    alt={t.title}
                    style={{ width: 74, height: 74, borderRadius: 14, objectFit: 'cover' }}
                  />
                  <div style={{ flex: 1 }}>
                    <div style={{ fontFamily: 'SonixHeavy', fontSize: 30, color: COLORS.white }}>{t.title}</div>
                    <div style={{ fontFamily: 'SonixBody', fontSize: 20, color: 'rgba(255,248,240,0.62)' }}>{t.artist}</div>
                  </div>
                  <div
                    style={{
                      width: 48,
                      height: 48,
                      borderRadius: '50%',
                      background: COLORS.pink,
                      display: 'flex',
                      alignItems: 'center',
                      justifyContent: 'center',
                    }}
                  >
                    <CheckIcon size={26} color={COLORS.ink} strokeWidth={3.6} />
                  </div>
                </div>
              );
            })}
          </div>
        </div>
      </div>

      {/* Bottom Ribbon: Hindi & English Hits */}
      <div
        style={{
          marginTop: 34,
          height: 300,
          borderRadius: 42,
          background: `linear-gradient(125deg, ${COLORS.red}, #cf2044)`,
          padding: '28px 46px',
          display: 'flex',
          flexDirection: 'column',
          justifyContent: 'space-between',
          overflow: 'hidden',
          transform: `translateY(${(1 - easeOutExpo((beat - 1.2) / 2.2)) * 120}px)`,
        }}
      >
        <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
          <div style={{ fontFamily: 'SonixWide', fontSize: 56, color: COLORS.white, letterSpacing: '-0.03em' }}>
            Hindi & English Hits.
          </div>
          <div
            style={{
              padding: '10px 26px',
              borderRadius: 99,
              background: COLORS.ink,
              color: '#fff',
              fontFamily: 'SonixHeavy',
              fontSize: 24,
              transform: `scale(${1 + audio.pulse * 0.04})`,
            }}
          >
            Curated Feeds · Instant Switch
          </div>
        </div>

        <div style={{ display: 'flex', gap: 18, transform: `translateX(${-beat * 26}px)` }}>
          {[...HI_COVERS, ...EN_COVERS, ...HI_COVERS.slice(0, 3)].map((c, i) => (
            <img
              key={`${c.file}-${i}`}
              src={staticFile(`covers/${c.file}`)}
              alt={c.title}
              style={{
                width: 158,
                height: 158,
                borderRadius: 20,
                objectFit: 'cover',
                flexShrink: 0,
                boxShadow: '0 14px 36px rgba(0,0,0,0.34)',
                border: '1.5px solid rgba(255,255,255,0.22)',
              }}
            />
          ))}
        </div>
      </div>
    </div>
  );
};
