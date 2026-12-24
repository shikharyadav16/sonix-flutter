import React from 'react';
import { Audio, staticFile, useCurrentFrame } from 'remotion';
import { FluidColors, FluidShaderBg } from './components/FluidShaderBg';
import { BEAT, FPS, SCENES } from './data/brand';
import { getAudioAt, mixHex } from './data/utils';
import { Scene01Intro } from './scenes/Scene01Intro';
import { Scene02Search } from './scenes/Scene02Search';
import { Scene03Collage } from './scenes/Scene03Collage';
import { Scene04Player } from './scenes/Scene04Player';
import { Scene05Lyrics } from './scenes/Scene05Lyrics';
import { Scene06Quality } from './scenes/Scene06Quality';
import { Scene07EqJarvis } from './scenes/Scene07EqJarvis';
import { Scene08Themes } from './scenes/Scene08Themes';
import { Scene09Free } from './scenes/Scene09Free';
import { Scene10Library } from './scenes/Scene10Library';
import { Scene11Finale } from './scenes/Scene11Finale';

export interface SonixAdProps {
  audioTrack?: 'mix' | 'fx' | 'none';
}

function backdropFor(beat: number): FluidColors {
  if (beat < SCENES.search[0]) {
    return { c0: '#09070e', c1: '#1b0d1f', c2: '#3f1126', c3: '#ff3b47', intensity: 0.72 };
  }
  if (beat < SCENES.collage[0]) {
    return { c0: '#78102b', c1: '#d1203e', c2: '#ff4951', c3: '#ff9fd4', intensity: 0.9 };
  }
  if (beat < SCENES.player[0]) {
    return { c0: '#09070e', c1: '#141022', c2: '#2d1236', c3: '#ff456e', intensity: 0.65 };
  }
  if (beat < SCENES.lyrics[0]) {
    const t = Math.min(1, (beat - SCENES.player[0]) / 4);
    return {
      c0: mixHex('#141022', '#260824', t),
      c1: mixHex('#2d1236', '#7b1138', t),
      c2: mixHex('#7b1138', '#e63946', t),
      c3: mixHex('#ff456e', '#ff9f68', t),
      intensity: 0.95,
    };
  }
  if (beat < SCENES.quality[0]) {
    // Rich Apple-Music-inspired liquid amber / crimson / deep indigo mesh behind Synced Lyrics!
    return { c0: '#1b1d36', c1: '#8c2d52', c2: '#f08c3a', c3: '#f7c96b', intensity: 1.0 };
  }
  if (beat < SCENES.eqJarvis[0]) {
    return { c0: '#faf4ee', c1: '#f7e6dc', c2: '#ffd7c9', c3: '#ff3b47', intensity: 0.45 };
  }
  if (beat < SCENES.themes[0]) {
    return beat - SCENES.eqJarvis[0] < 5.5
      ? { c0: '#0a0714', c1: '#1c1238', c2: '#4c1d95', c3: '#22d3ee', intensity: 0.92 }
      : { c0: '#080b1c', c1: '#12214f', c2: '#2563eb', c3: '#8b5cf6', intensity: 0.95 };
  }
  return { c0: '#09070e', c1: '#141022', c2: '#2f1232', c3: '#ff425e', intensity: 0.7 };
}

export const SonixAd: React.FC<SonixAdProps> = ({ audioTrack = 'mix' }) => {
  const frame = useCurrentFrame();
  const time = frame / FPS;
  const beat = time / BEAT;
  const audio = getAudioAt(frame);

  const bg = backdropFor(beat);
  const useFluid =
    beat < SCENES.search[0] ||
    (beat >= SCENES.collage[0] && beat < SCENES.quality[0]) ||
    (beat >= SCENES.eqJarvis[0] && beat < SCENES.themes[0]);

  return (
    <div style={{ position: 'relative', width: 1920, height: 1080, overflow: 'hidden', background: '#09070e' }}>
      {/* Single persistent Three.js WebGL fluid shader backdrop (initialized ONCE!) */}
      <div style={{ position: 'absolute', inset: 0, opacity: useFluid ? 1 : 0 }}>
        <FluidShaderBg
          colors={bg}
          time={time}
          energy={audio.bass * 0.65 + audio.pulse * 0.35}
          swirl={beat >= SCENES.lyrics[0] && beat < SCENES.quality[0] ? 0.65 : 0.15}
        />
      </div>

      {/* Scene router */}
      {beat < SCENES.intro[1] && <Scene01Intro beat={beat - SCENES.intro[0]} audio={audio} />}
      {beat >= SCENES.search[0] && beat < SCENES.search[1] && (
        <Scene02Search beat={beat - SCENES.search[0]} audio={audio} />
      )}
      {beat >= SCENES.collage[0] && beat < SCENES.collage[1] && (
        <Scene03Collage beat={beat - SCENES.collage[0]} audio={audio} />
      )}
      {beat >= SCENES.player[0] && beat < SCENES.player[1] && (
        <Scene04Player beat={beat - SCENES.player[0]} audio={audio} />
      )}
      {beat >= SCENES.lyrics[0] && beat < SCENES.lyrics[1] && (
        <Scene05Lyrics beat={beat - SCENES.lyrics[0]} audio={audio} />
      )}
      {beat >= SCENES.quality[0] && beat < SCENES.quality[1] && (
        <Scene06Quality beat={beat - SCENES.quality[0]} audio={audio} />
      )}
      {beat >= SCENES.eqJarvis[0] && beat < SCENES.eqJarvis[1] && (
        <Scene07EqJarvis beat={beat - SCENES.eqJarvis[0]} audio={audio} />
      )}
      {beat >= SCENES.themes[0] && beat < SCENES.themes[1] && (
        <Scene08Themes beat={beat - SCENES.themes[0]} audio={audio} />
      )}
      {beat >= SCENES.free[0] && beat < SCENES.free[1] && (
        <Scene09Free beat={beat - SCENES.free[0]} audio={audio} />
      )}
      {beat >= SCENES.library[0] && beat < SCENES.library[1] && (
        <Scene10Library beat={beat - SCENES.library[0]} audio={audio} />
      )}
      {beat >= SCENES.finale[0] && <Scene11Finale beat={beat - SCENES.finale[0]} audio={audio} />}

      {/* Audio bed (mix = full mastered music + FX; fx = FX-only stem for voiceover!) */}
      {audioTrack !== 'none' && (
        <Audio src={staticFile(audioTrack === 'fx' ? 'fx.wav' : 'mix.wav')} volume={1} />
      )}
    </div>
  );
};
