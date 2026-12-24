import React from 'react';
import { Composition } from 'remotion';
import './styles.css';
import { ensureFontsLoaded } from './loadFonts';
import { SonixAd } from './SonixAd';
import { FPS, TOTAL_FRAMES } from './data/brand';

ensureFontsLoaded();

export const RemotionRoot: React.FC = () => {
  return (
    <>
      <Composition
        id="SonixAd"
        component={SonixAd}
        durationInFrames={TOTAL_FRAMES}
        fps={FPS}
        width={1920}
        height={1080}
        defaultProps={{ audioTrack: 'mix' as const }}
      />
      <Composition
        id="SonixAdFx"
        component={SonixAd}
        durationInFrames={TOTAL_FRAMES}
        fps={FPS}
        width={1920}
        height={1080}
        defaultProps={{ audioTrack: 'fx' as const }}
      />
    </>
  );
};
