import type { ComponentProps, ReactNode } from 'react';

import { Tabs, TabsContent, TabsList, TabsTrigger } from '@/components/ui/tabs';
import { useStore } from '@/store';

import { AudioSettings } from './audio-settings';
import { ControlsSettings } from './controls-settings';
import { GraphicsSettings } from './graphics-settings';
import { PrivacySettings } from './privacy-settings';
import { SETTINGS_ROWS } from './settings-rows';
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

/**
 * What scrolls below a title, with room for the lines around what has the focus. It's as wide as the title and the
 * buttons around it, however wide scrollbars are: on phones they don't take any room.
 */
export function Scrolling({ children, ...props }: ComponentProps<'div'>) {
  return (
    <div className='@container flex min-h-0 flex-col'>
      <div
        {...props}
        className='relative -mx-1 -my-1 -mr-4 grid min-h-0 scrollbar-thin [scrollbar-color:var(--input)_transparent] overflow-y-auto overscroll-contain p-1 outline-none small:-mr-3 small:pr-0'
      >
        <div className='grid w-[100cqw] grid-cols-1'>{children}</div>
      </div>
    </div>
  );
}

/** Tabs of the same size, whatever is in them. A single one needs no tabs. */
export function Panels({
  panels,
}: {
  /** `short` is for where there's no room for the name. */
  panels: { name: string; short?: string; content: ReactNode }[];
}) {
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
        {panels.map(({ name, short }) => (
          <TabsTrigger key={name} value={name} className='font-bold max-sm:flex-auto max-sm:px-0.5 max-sm:text-xs'>
            {short ? (
              <>
                <span className='max-sm:hidden'>{name}</span>
                <span className='sm:hidden'>{short}</span>
              </>
            ) : (
              name
            )}
          </TabsTrigger>
        ))}
      </TabsList>
      {/* All in one place, so it never changes size. Each of them scrolls on its own. */}
      <div className='grid min-h-0 grid-cols-1 grid-rows-[minmax(0,1fr)]'>
        {panels.map(({ name, content }) => (
          <TabsContent
            key={name}
            value={name}
            forceMount
            className='col-start-1 row-start-1 flex min-h-0 flex-col data-[state=inactive]:invisible'
          >
            <Scrolling>
              <div className={SETTINGS_ROWS}>{content}</div>
            </Scrolling>
          </TabsContent>
        ))}
      </div>
    </Tabs>
  );
}

/** All the settings there are, the same before joining and while playing. */
export function SettingsTabs() {
  // Guests have nothing to do with anyone for longer than they play
  const hasPrivacy = useStore((state) => state.privacy !== null);
  return <Panels panels={hasPrivacy ? TABS : TABS.filter(({ name }) => name !== 'Privacy')} />;
}
