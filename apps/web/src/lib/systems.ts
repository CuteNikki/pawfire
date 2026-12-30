import { REPOSITORY_URL } from './site';

/** What someone visits with. */
export type System = 'windows' | 'linux' | 'mac' | 'phone';

/** The programs for computers, in the newest release at GitHub that isn't only a try. */
const fileOf = (name: string) => `${REPOSITORY_URL}/releases/latest/download/${name}`;
export const PROGRAMS = {
  windows: fileOf('pawfire-windows.zip'),
  mac: fileOf('pawfire-macos.zip'),
  linux: fileOf('pawfire-linux.tar.gz'),
} as const;

/** Which system a browser says it runs on. A tablet from Apple says it's a Mac. */
export function systemOf(agent: string): System | null {
  if (/android|iphone|ipad|ipod|mobile/i.test(agent)) return 'phone';
  if (/windows/i.test(agent)) return 'windows';
  if (/macintosh|mac os/i.test(agent)) return 'mac';
  if (/linux|x11/i.test(agent) && !/cros/i.test(agent)) return 'linux';
  return null;
}
