import { cn } from 'cn';
import type { ComponentProps, ReactNode } from 'react';

import { Tabs, TabsContent, TabsList, TabsTrigger } from '@/components/ui/tabs';
import { useStore } from '@/store';

import { AudioSettings } from './audio-settings';
import { ControlsSettings } from './controls-settings';
import { GraphicsSettings } from './graphics-settings';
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

/** Two next to each other where there's room, and further apart than what each of them is made of. */
export const SETTINGS_ROWS = 'grid min-w-0 grid-cols-1 content-start gap-x-8 gap-y-6 @lg:grid-cols-2';

/**
 * What scrolls below a title, with room for the lines around what has the focus. It's as wide as the title and the
 * buttons around it, however wide scrollbars are: on phones they don't take any room.
 */
export function Scrolling({ children, ...props }: ComponentProps<'div'>) {
  return (
    <div className='@container flex min-h-0 flex-col'>
      <div
        {...props}
        className='relative -mx-1 -my-1 -mr-4 grid min-h-0 scrollbar-thin [scrollbar-color:var(--input)_transparent] overflow-y-auto overscroll-contain p-1 outline-none'
      >
        <div className='grid w-[100cqw] grid-cols-1'>{children}</div>
      </div>
    </div>
  );
}

/** Tabs of the same size, whatever is in them. A single one needs no tabs. */
export function Panels({ panels }: { panels: { name: string; content: ReactNode }[] }) {
  const [first] = panels;
  if (!first) return null;
  if (panels.length === 1) {
    return (
      <Scrolling>
        <div className={SETTINGS_ROWS}>{first.content}</div>
      </Scrolling>
    );
  }
  return (
    <Tabs defaultValue={first.name} className='min-h-0 gap-4'>
      <TabsList className='w-full'>
        {panels.map(({ name }) => (
          <TabsTrigger key={name} value={name} className='font-bold max-sm:flex-auto max-sm:px-0.5 max-sm:text-xs'>
            {name}
          </TabsTrigger>
        ))}
      </TabsList>
      {/* All in one place, so it never changes size */}
      <Scrolling>
        {panels.map(({ name, content }) => (
          <TabsContent
            key={name}
            value={name}
            forceMount
            className={cn('col-start-1 row-start-1 data-[state=inactive]:invisible', SETTINGS_ROWS)}
          >
            {content}
          </TabsContent>
        ))}
      </Scrolling>
    </Tabs>
  );
}

/** All the settings there are, the same before joining and while playing. */
export function SettingsTabs() {
  // Guests have nothing to do with anyone for longer than they play
  const hasPrivacy = useStore((state) => state.privacy !== null);
  return <Panels panels={hasPrivacy ? TABS : TABS.filter(({ name }) => name !== 'Privacy')} />;
}
