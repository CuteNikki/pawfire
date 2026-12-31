export const SITE_NAME = 'Pawfire';
export const SITE_URL = process.env['NEXT_PUBLIC_SITE_URL'] || 'http://localhost:3001';
export const SITE_ABOUT =
  'Pawfire is a cozy little island in your browser. Go fishing, dance with your friends, or just sit by the fire and talk.';
/** The same for search engines and links, where nothing around it says how to play. */
export const SITE_DESCRIPTION =
  'Pawfire is a cozy little island for you and your friends. Go fishing, dance, or just sit by the fire and talk, with voice chat. Play it in your browser, or get it for your computer.';
/** Where the game is. */
export const GAME_URL = process.env['NEXT_PUBLIC_GAME_URL'] || 'http://localhost:3002';
export const REPOSITORY_URL = 'https://github.com/CuteNikki/pawfire';

interface PageLink {
  href: string;
  title: string;
}

/** The pages in the bar at the top. */
export const PAGES: PageLink[] = [
  { href: '/game', title: 'The game' },
  { href: '/characters', title: 'Characters' },
  { href: '/guide', title: 'How to play' },
  { href: '/news', title: 'News' },
  { href: '/help', title: 'Help' },
];
export const DOWNLOAD_PAGE: PageLink = { href: '/download', title: 'Download' };
export const RULES_PAGE: PageLink = { href: '/rules', title: 'Being kind' };
export const LEGAL_PAGES: PageLink[] = [
  { href: '/terms', title: 'Terms' },
  { href: '/privacy', title: 'Privacy' },
  { href: '/imprint', title: 'Legal notice' },
  { href: '/credits', title: 'Credits' },
];
