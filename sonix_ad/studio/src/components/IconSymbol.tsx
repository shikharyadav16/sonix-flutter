import React from 'react';
import { SONIX_SYMBOL } from '../data/brand';

interface IconSymbolProps {
  size: number;
  color?: string;
  gradient?: [string, string];
  idSuffix?: string;
  glow?: string;
  style?: React.CSSProperties;
}

/**
 * Exact hollow music-note symbol extracted directly from the center of
 * D:\VS Code\project-temp\song_player_mobile\icon.jpg (no background box!).
 */
export const IconSymbol: React.FC<IconSymbolProps> = ({
  size,
  color = '#ffffff',
  gradient,
  idSuffix = 'main',
  glow,
  style,
}) => {
  const aspect = SONIX_SYMBOL.width / SONIX_SYMBOL.height;
  const width = size * aspect;
  const gradId = `sonix-sym-grad-${idSuffix}`;

  return (
    <svg
      width={width}
      height={size}
      viewBox={SONIX_SYMBOL.viewBox}
      style={{
        display: 'block',
        overflow: 'visible',
        filter: glow ? `drop-shadow(0 0 ${size * 0.22}px ${glow})` : undefined,
        ...style,
      }}
    >
      {gradient && (
        <defs>
          <linearGradient id={gradId} x1="0%" y1="0%" x2="100%" y2="100%">
            <stop offset="0%" stopColor={gradient[0]} />
            <stop offset="100%" stopColor={gradient[1]} />
          </linearGradient>
        </defs>
      )}
      <path
        d={SONIX_SYMBOL.d}
        fill={gradient ? `url(#${gradId})` : color}
        fillRule="evenodd"
      />
    </svg>
  );
};
