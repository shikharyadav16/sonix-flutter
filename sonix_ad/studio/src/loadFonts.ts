import { continueRender, delayRender, staticFile } from 'remotion';

const FONT_LIST: Array<[string, string, string?]> = [
  ['SonixWide', 'fonts/Wide.ttf'],
  ['SonixHeavy', 'fonts/Heavy.ttf'],
  ['SonixBody', 'fonts/Body.ttf'],
  ['Inter', 'fonts/Inter.ttf', '100 900'],
  ['Outfit', 'fonts/Outfit.ttf', '100 900'],
  ['PlusJakartaSans', 'fonts/PlusJakartaSans.ttf', '200 800'],
  ['Manrope', 'fonts/Manrope.ttf', '200 800'],
  ['DMSans', 'fonts/DMSans.ttf', '100 1000'],
  ['Montserrat', 'fonts/Montserrat.ttf', '100 900'],
  ['RobotoSlab', 'fonts/RobotoSlab.ttf', '100 900'],
  ['SourceSans3', 'fonts/SourceSans3.ttf', '200 900'],
  ['Poppins', 'fonts/Poppins-Regular.ttf', '400'],
  ['Poppins', 'fonts/Poppins-Medium.ttf', '500'],
  ['Poppins', 'fonts/Poppins-SemiBold.ttf', '600'],
  ['Poppins', 'fonts/Poppins-Bold.ttf', '700 900'],
];

let started = false;

export function ensureFontsLoaded() {
  if (started || typeof window === 'undefined') return;
  started = true;
  const handle = delayRender('Loading Sonix fonts');
  Promise.all(
    FONT_LIST.map(([family, file, weight]) => {
      const f = new FontFace(family, `url(${staticFile(file)})`, weight ? { weight } : undefined);
      return f
        .load()
        .then((loaded) => {
          document.fonts.add(loaded);
        })
        .catch(() => {
          // Keep going if a single font fallback occurs
        });
    }),
  ).finally(() => continueRender(handle));
}
