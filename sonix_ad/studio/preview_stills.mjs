import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { bundle } from '@remotion/bundler';
import { openBrowser, renderStill, selectComposition } from '@remotion/renderer';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const BEAT = 60 / 171;
const FPS = 60;
const b2f = (b) => Math.round(b * BEAT * FPS);

// 16 key beats spanning every single scene & transition!
const TARGETS = [
  ['01_intro_logo', b2f(1.8)],
  ['02_intro_search', b2f(10.8)],
  ['03_search_drop', b2f(21.5)],
  ['04_collage_one', b2f(31.5)],
  ['05_collage_vibe', b2f(36.5)],
  ['06_player_vinyl', b2f(48.0)],
  ['07_lyrics_1', b2f(64.5)],
  ['08_lyrics_2', b2f(72.5)],
  ['09_quality_320', b2f(90.2)],
  ['10_eq_bass', b2f(97.0)],
  ['11_jarvis_voice', b2f(102.0)],
  ['12_themes_19', b2f(108.5)],
  ['13_themes_flip', b2f(115.6)],
  ['14_free_climax', b2f(126.5)],
  ['15_library_bento', b2f(139.0)],
  ['16_finale_logo', b2f(156.5)],
];

const outDir = path.join(__dirname, 'out', 'stills');
import fs from 'node:fs';
fs.mkdirSync(outDir, { recursive: true });

console.log('Bundling Remotion composition...');
const serveUrl = await bundle({
  entryPoint: path.join(__dirname, 'src', 'index.ts'),
  webpackOverride: (c) => c,
});

const browser = await openBrowser('chrome', {
  chromiumOptions: {
    gl: 'angle',
    args: ['--ignore-gpu-blocklist'],
  },
});

const composition = await selectComposition({
  serveUrl,
  id: 'SonixAd',
  puppeteerInstance: browser,
});

const t0 = Date.now();
for (const [name, frame] of TARGETS) {
  const s = Date.now();
  await renderStill({
    composition,
    serveUrl,
    output: path.join(outDir, `${name}.jpg`),
    frame,
    imageFormat: 'jpeg',
    jpegQuality: 90,
    scale: 0.5, // 960x540 crisp preview frames
    puppeteerInstance: browser,
  });
  console.log(`Rendered ${name} (f${frame}) in ${Date.now() - s}ms`);
}
console.log(`All 16 stills rendered in ${((Date.now() - t0) / 1000).toFixed(1)}s`);
await browser.close({ silent: false });
