import React from 'react';

interface IconProps {
  size?: number;
  color?: string;
  strokeWidth?: number;
}

export const SearchIcon: React.FC<IconProps> = ({ size = 28, color = 'currentColor', strokeWidth = 2.6 }) => (
  <svg width={size} height={size} viewBox="0 0 24 24" fill="none" stroke={color} strokeWidth={strokeWidth} strokeLinecap="round" strokeLinejoin="round">
    <circle cx="11" cy="11" r="7" />
    <path d="m20 20-3.5-3.5" />
  </svg>
);

export const ArrowRightIcon: React.FC<IconProps> = ({ size = 28, color = 'currentColor', strokeWidth = 2.6 }) => (
  <svg width={size} height={size} viewBox="0 0 24 24" fill="none" stroke={color} strokeWidth={strokeWidth} strokeLinecap="round" strokeLinejoin="round">
    <path d="M5 12h14" />
    <path d="m13 5 7 7-7 7" />
  </svg>
);

export const PlayIcon: React.FC<IconProps> = ({ size = 28, color = 'currentColor' }) => (
  <svg width={size} height={size} viewBox="0 0 24 24" fill={color}>
    <path d="M6.5 4.2a1 1 0 0 1 1.5-.86l12.2 7.8a1 1 0 0 1 0 1.72L8 20.66a1 1 0 0 1-1.5-.86V4.2Z" />
  </svg>
);

export const PauseIcon: React.FC<IconProps> = ({ size = 28, color = 'currentColor' }) => (
  <svg width={size} height={size} viewBox="0 0 24 24" fill={color}>
    <rect x="6" y="4" width="4.5" height="16" rx="1.6" />
    <rect x="13.5" y="4" width="4.5" height="16" rx="1.6" />
  </svg>
);

export const SkipIcon: React.FC<IconProps & { back?: boolean }> = ({ size = 26, color = 'currentColor', back = false }) => (
  <svg width={size} height={size} viewBox="0 0 24 24" fill={color} style={{ transform: back ? 'scaleX(-1)' : undefined }}>
    <path d="M5 5.2a1 1 0 0 1 1.56-.83l9.2 6.3a1 1 0 0 1 0 1.66l-9.2 6.3A1 1 0 0 1 5 17.8V5.2Z" />
    <rect x="16.8" y="4.5" width="2.7" height="15" rx="1.3" />
  </svg>
);

export const HeartIcon: React.FC<IconProps & { filled?: boolean }> = ({ size = 26, color = 'currentColor', filled = false }) => (
  <svg width={size} height={size} viewBox="0 0 24 24" fill={filled ? color : 'none'} stroke={color} strokeWidth={2.2} strokeLinejoin="round">
    <path d="M12 20.5s-7.5-4.7-9.2-9.2A5.1 5.1 0 0 1 12 6.7a5.1 5.1 0 0 1 9.2 4.6C19.5 15.8 12 20.5 12 20.5Z" />
  </svg>
);

export const MicIcon: React.FC<IconProps> = ({ size = 28, color = 'currentColor' }) => (
  <svg width={size} height={size} viewBox="0 0 24 24" fill="none" stroke={color} strokeWidth={2.2} strokeLinecap="round" strokeLinejoin="round">
    <rect x="9" y="2.5" width="6" height="11" rx="3" fill={color} fillOpacity={0.2} />
    <path d="M5 10.5a7 7 0 0 0 14 0" />
    <path d="M12 17.5V21" />
    <path d="M8.5 21h7" />
  </svg>
);

export const CheckIcon: React.FC<IconProps> = ({ size = 28, color = 'currentColor', strokeWidth = 3.1 }) => (
  <svg width={size} height={size} viewBox="0 0 24 24" fill="none" stroke={color} strokeWidth={strokeWidth} strokeLinecap="round" strokeLinejoin="round">
    <path d="m5 12.5 4.6 4.6L19 7" />
  </svg>
);

export const DownloadIcon: React.FC<IconProps> = ({ size = 28, color = 'currentColor', strokeWidth = 2.6 }) => (
  <svg width={size} height={size} viewBox="0 0 24 24" fill="none" stroke={color} strokeWidth={strokeWidth} strokeLinecap="round" strokeLinejoin="round">
    <path d="M12 4v11.5" />
    <path d="m7 10.8 5 5 5-5" />
    <path d="M5 19.5h14" />
  </svg>
);

export const SparkleIcon: React.FC<{ size?: number; color?: string }> = ({ size = 40, color = '#fff' }) => (
  <svg width={size} height={size} viewBox="0 0 24 24" fill={color}>
    <path d="M12 1.5l2.1 7.1L21.5 11l-7.4 2.4L12 20.5l-2.1-7.1L2.5 11l7.4-2.4L12 1.5Z" />
  </svg>
);

export const WaveBars: React.FC<{
  bars: number[];
  height: number;
  width: number;
  color: string;
  gap?: number;
  minFrac?: number;
}> = ({ bars, height, width, color, gap = 6, minFrac = 0.14 }) => {
  const n = bars.length;
  const bw = (width - gap * (n - 1)) / n;
  return (
    <div style={{ display: 'flex', alignItems: 'center', gap, height, width }}>
      {bars.map((v, i) => {
        const h = Math.max(height * minFrac, Math.min(height, v * height));
        return (
          <div
            key={i}
            style={{
              width: bw,
              height: h,
              borderRadius: bw,
              background: color,
            }}
          />
        );
      })}
    </div>
  );
};
