export const SITE_NAME = 'Pawfire';
export const SITE_URL = process.env['NEXT_PUBLIC_SITE_URL'] || 'http://localhost:3001';
export const SITE_ABOUT =
  'Pawfire is a cozy little island in your browser. Go fishing, dance with your friends, or just sit by the fire together.';
/** Where the game is. */
export const GAME_URL = process.env['NEXT_PUBLIC_GAME_URL'] || 'http://localhost:5173';
export const REPOSITORY_URL = 'https://github.com/CuteNikki/pawfire';

/** The programs for computers, in the newest release at GitHub that isn't only a try. */
export const DOWNLOADS = [
  { system: 'Windows', file: 'pawfire-windows.zip' },
  { system: 'Linux', file: 'pawfire-linux.tar.gz' },
].map(({ system, file }) => ({ system, href: `${REPOSITORY_URL}/releases/latest/download/${file}` }));

/** The parts of the front page. */
export const PARTS = [
  { id: 'animals', title: 'Animals' },
  { id: 'together', title: 'What to do' },
  { id: 'download', title: 'Download' },
  { id: 'questions', title: 'Questions' },
] as const;
