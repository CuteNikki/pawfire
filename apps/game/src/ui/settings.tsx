import { useStore } from '@/store';

import { AudioSettings } from './audio-settings';
import { ControlsSettings } from './controls-settings';
import { GraphicsSettings } from './graphics-settings';
import { Panels } from './panels';
import { PrivacySettings } from './privacy-settings';
import { ViewSettings } from './view-settings';

const TABS = [
  { name: 'Graphics', content: <GraphicsSettings /> },
  { name: 'View', content: <ViewSettings /> },
  { name: 'Audio', content: <AudioSettings /> },
  { name: 'Privacy', content: <PrivacySettings /> },
  { name: 'Controls', content: <ControlsSettings /> },
];

/** For what they're in: they scroll on their own, below its title. */
export const SETTINGS_SIZE = 'flex flex-col sm:max-w-2xl';

/** All the settings there are, the same before joining and while playing. */
export function SettingsTabs() {
  // Guests have nothing to do with anyone for longer than they play
  const hasPrivacy = useStore((state) => state.privacy !== null);
  return <Panels panels={hasPrivacy ? TABS : TABS.filter(({ name }) => name !== 'Privacy')} />;
}
