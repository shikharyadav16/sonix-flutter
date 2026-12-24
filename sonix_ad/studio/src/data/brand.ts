import symbolData from '../../public/sonix-symbol.json';

export const FPS = 60;
export const BPM = 171;
export const BEAT = 60 / BPM; // 0.350877s

// Total length: 160 beats = 56.140s (right under 60s!)
export const TOTAL_BEATS = 160;
export const DURATION_SEC = TOTAL_BEATS * BEAT;
export const TOTAL_FRAMES = Math.round(DURATION_SEC * FPS); // 3368 frames @ 60fps

export const b2f = (beat: number) => Math.round(beat * BEAT * FPS);
export const s2f = (sec: number) => Math.round(sec * FPS);

// Exact extracted vector symbol from D:\VS Code\project-temp\song_player_mobile\icon.jpg
export const SONIX_SYMBOL = symbolData;

export const COLORS = {
  ink: '#09070e',
  inkSoft: '#13101c',
  obsidian: '#0d0b14',
  white: '#fff8f0',
  cream: '#f7f2ec',
  red: '#ff3b47',
  coral: '#ff5247',
  pink: '#ff9fd4',
  violet: '#8b5cf6',
  blue: '#3b82f6',
  cyan: '#38e8ff',
  amber: '#ffb347',
  mint: '#55f3cf',
} as const;

export interface CoverItem {
  file: string;
  title: string;
  artist: string;
  lang: 'en' | 'hi';
}

// 30 unique covers fetched directly from the app's JioSaavn backend (c27 duplicate skipped)
export const COVERS: CoverItem[] = [
  { file: 'c0.jpg', title: 'Blinding Lights', artist: 'The Weeknd', lang: 'en' },
  { file: 'c1.jpg', title: 'Espresso', artist: 'Sabrina Carpenter', lang: 'en' },
  { file: 'c2.jpg', title: 'Bad Habits', artist: 'Ed Sheeran', lang: 'en' },
  { file: 'c3.jpg', title: 'Levitating', artist: 'Dua Lipa', lang: 'en' },
  { file: 'c4.jpg', title: 'STAY', artist: 'The Kid Laroi, Justin Bieber', lang: 'en' },
  { file: 'c5.jpg', title: 'Faded', artist: 'Alan Walker', lang: 'en' },
  { file: 'c6.jpg', title: 'Sweater Weather', artist: 'The Neighbourhood', lang: 'en' },
  { file: 'c7.jpg', title: 'Peaches', artist: 'Justin Bieber', lang: 'en' },
  { file: 'c8.jpg', title: 'The Hills', artist: 'The Weeknd', lang: 'en' },
  { file: 'c9.jpg', title: 'Unholy', artist: 'Sam Smith, Kim Petras', lang: 'en' },
  { file: 'c10.jpg', title: 'Love Me Like You Do', artist: 'Ellie Goulding', lang: 'en' },
  { file: 'c11.jpg', title: 'People', artist: 'Libianca', lang: 'en' },
  { file: 'c12.jpg', title: 'Let Me Love You', artist: 'DJ Snake', lang: 'en' },
  { file: 'c13.jpg', title: 'On The Floor', artist: 'Jennifer Lopez', lang: 'en' },
  { file: 'c14.jpg', title: 'Cheap Thrills', artist: 'Sia', lang: 'en' },
  { file: 'c15.jpg', title: 'Uptown Funk', artist: 'Mark Ronson', lang: 'en' },
  { file: 'c16.jpg', title: 'Do I Wanna Know?', artist: 'Arctic Monkeys', lang: 'en' },
  { file: 'c17.jpg', title: 'One Dance', artist: 'Drake', lang: 'en' },
  { file: 'c18.jpg', title: 'Rather Be', artist: 'Clean Bandit', lang: 'en' },
  { file: 'c19.jpg', title: 'Kesariya', artist: 'Arijit Singh', lang: 'hi' },
  { file: 'c20.jpg', title: 'Apna Bana Le', artist: 'Arijit Singh', lang: 'hi' },
  { file: 'c21.jpg', title: 'Satranga', artist: 'Arijit Singh', lang: 'hi' },
  { file: 'c22.jpg', title: 'Heeriye', artist: 'Jasleen Royal, Arijit', lang: 'hi' },
  { file: 'c23.jpg', title: 'Tum Hi Ho', artist: 'Arijit Singh', lang: 'hi' },
  { file: 'c24.jpg', title: 'O Maahi', artist: 'Pritam, Arijit Singh', lang: 'hi' },
  { file: 'c25.jpg', title: 'Raataan Lambiyan', artist: 'Jubin Nautiyal', lang: 'hi' },
  { file: 'c26.jpg', title: 'Chaleya', artist: 'Anirudh, Arijit Singh', lang: 'hi' },
  { file: 'c28.jpg', title: 'Shayad', artist: 'Pritam, Arijit Singh', lang: 'hi' },
  { file: 'c29.jpg', title: 'Ilahi', artist: 'Pritam, Arijit Singh', lang: 'hi' },
  { file: 'c30.jpg', title: 'Kun Faaya Kun', artist: 'A.R. Rahman', lang: 'hi' },
];

export interface ThemeSpec {
  name: string;
  font: string;
  radius: number;
  round: boolean;
  dark: [string, string, string, string]; // bg, surface, accent, secondary
  light: [string, string, string, string];
  cover: string;
}

// All 19 REAL themes from lib/themes/player_style.dart
export const THEMES: ThemeSpec[] = [
  { name: 'Mono', font: 'Inter', radius: 10, round: false, dark: ['#131416', '#252629', '#efefe4', '#a7a79f'], light: ['#f3f3eb', '#fdfdf8', '#20201c', '#606058'], cover: 'c0.jpg' },
  { name: 'Violet', font: 'Poppins', radius: 12, round: false, dark: ['#282728', '#1d1c1e', '#cd67ff', '#b3adb7'], light: ['#f9f5fc', '#ffffff', '#8721b6', '#675a6c'], cover: 'c1.jpg' },
  { name: 'Grove', font: 'Manrope', radius: 28, round: false, dark: ['#121716', '#283632', '#b3e3d2', '#bccac6'], light: ['#edf6f0', '#f9fffc', '#11674f', '#455e57'], cover: 'c3.jpg' },
  { name: 'Linen', font: 'DMSans', radius: 24, round: false, dark: ['#141311', '#252320', '#f6ede1', '#bfb5aa'], light: ['#ffffff', '#f3f3f3', '#080808', '#686868'], cover: 'c14.jpg' },
  { name: 'Pulse', font: 'Outfit', radius: 24, round: false, dark: ['#181820', '#343542', '#d3ee58', '#bdbccb'], light: ['#f6f7ed', '#fffffb', '#536b06', '#575e45'], cover: 'c19.jpg' },
  { name: 'Orbit', font: 'DMSans', radius: 20, round: true, dark: ['#050407', '#211929', '#d7b2ff', '#cdbed6'], light: ['#faf5fc', '#fffaff', '#763591', '#634b69'], cover: 'c5.jpg' },
  { name: 'Prism', font: 'PlusJakartaSans', radius: 22, round: true, dark: ['#090910', '#1e1e2b', '#d3e762', '#b3b2c7'], light: ['#f7f6fc', '#ffffff', '#546612', '#59576d'], cover: 'c2.jpg' },
  { name: 'Bloom', font: 'Montserrat', radius: 20, round: false, dark: ['#0c081a', '#242134', '#ef86d8', '#b6aec6'], light: ['#fff6fb', '#ffffff', '#a12678', '#66536b'], cover: 'c21.jpg' },
  { name: 'Encore', font: 'RobotoSlab', radius: 16, round: false, dark: ['#101014', '#262327', '#ffc736', '#b6b4b9'], light: ['#fff9eb', '#ffffff', '#885203', '#695d50'], cover: 'c8.jpg' },
  { name: 'Vault', font: 'DMSans', radius: 16, round: false, dark: ['#0e0f14', '#1d202d', '#ff355a', '#adafbc'], light: ['#f5f6fb', '#ffffff', '#c11642', '#565869'], cover: 'c0.jpg' },
  { name: 'Backstage', font: 'SourceSans3', radius: 10, round: false, dark: ['#141313', '#252321', '#a4adff', '#c5beb7'], light: ['#f8f2e9', '#fffbf6', '#404baf', '#645750'], cover: 'c25.jpg' },
  { name: 'Mulberry', font: 'SourceSans3', radius: 16, round: false, dark: ['#212021', '#302d30', '#e170b2', '#c4b9c1'], light: ['#fff6fb', '#ffffff', '#a22d74', '#775469'], cover: 'c22.jpg' },
  { name: 'Press', font: 'Inter', radius: 30, round: true, dark: ['#111111', '#242422', '#f4f0e9', '#c0bcb7'], light: ['#eae8e5', '#f7f6f2', '#141312', '#58544e'], cover: 'c15.jpg' },
  { name: 'Catalog', font: 'DMSans', radius: 12, round: false, dark: ['#2b2b2d', '#3e4043', '#f4cd69', '#c4c6c8'], light: ['#f4f4f1', '#ffffff', '#815404', '#575b5f'], cover: 'c28.jpg' },
  { name: 'Stereo', font: 'Outfit', radius: 22, round: true, dark: ['#070708', '#1c1c1f', '#57dbfb', '#b2b2bd'], light: ['#eff9fb', '#ffffff', '#00687e', '#4e636c'], cover: 'c4.jpg' },
  { name: 'Flux', font: 'Manrope', radius: 18, round: false, dark: ['#16131d', '#231f2d', '#55f3cf', '#b9b4c8'], light: ['#f5f4fa', '#ffffff', '#006d58', '#545166'], cover: 'c7.jpg' },
  { name: 'Live', font: 'Poppins', radius: 14, round: false, dark: ['#070609', '#1c1b20', '#ff5081', '#c4c1ca'], light: ['#fff8fa', '#ffffff', '#c41153', '#675c63'], cover: 'c20.jpg' },
  { name: 'Noir', font: 'PlusJakartaSans', radius: 10, round: false, dark: ['#090909', '#212121', '#ffffff', '#bbbbbb'], light: ['#f2f2f2', '#ffffff', '#191919', '#616161'], cover: 'c16.jpg' },
  { name: 'Sunset', font: 'Montserrat', radius: 14, round: false, dark: ['#111114', '#212125', '#ff859b', '#bdbac4'], light: ['#fff5ef', '#ffffff', '#b12859', '#605157'], cover: 'c30.jpg' },
];

// Scene timeline in beats (160 beats = 56.140s @ 171 BPM) — locked to audio drops & vocals!
export const SCENES = {
  intro: [0, 16],       // 0.00 - 5.61s: Logo -> Search pill types "Blinding Lights"
  search: [16, 28],     // 5.61 - 9.82s: DROP! Global Search stack & hero snap
  collage: [28, 40],    // 9.82 - 14.04s: 30-Cover 3D parallax collage ("One app. Every vibe.")
  player: [40, 60],     // 14.04 - 21.05s: Glass Now Playing + Vinyl + liquid shader
  lyrics: [60, 84],     // 21.05 - 29.47s: Real LRCLIB synced lyrics (exact vocal sync!)
  quality: [84, 93],    // 29.47 - 32.63s: 48 -> 96 -> 160 -> 320 kbps + stereo FFT
  eqJarvis: [93, 104],  // 32.63 - 36.49s: 5-Band EQ & Bass Boost + Jarvis Voice Search
  themes: [104, 118],   // 36.49 - 41.40s: 19 Themes 3D coverflow + Light/Dark flip
  free: [118, 132],     // 41.40 - 46.32s: CHORUS DROP -> 100% Free! No Ads. No Paywall.
  library: [132, 144],  // 46.32 - 50.53s: Downloads, Offline, Playlists, Sleep Timer, Hindi & English
  finale: [144, 160],   // 50.53 - 56.14s: 3D vortex ring -> Exact icon.jpg symbol + Sonix Music
} as const;
