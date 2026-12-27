import { useState, type ComponentProps, type ReactNode } from 'react';

import { Tabs, TabsContent, TabsList, TabsTrigger } from '@/components/ui/tabs';

import { SETTINGS_ROWS } from './settings-rows';
import { ShownContext } from './shown';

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
  const [picked, setPicked] = useState<string>();
  if (!first) return null;
  if (panels.length === 1) {
    return (
      <Scrolling>
        <div className={SETTINGS_ROWS}>{first.content}</div>
      </Scrolling>
    );
  }
  // The picked one may be gone by now
  const shown = panels.find(({ name }) => name === picked) ?? first;
  return (
    <Tabs value={shown.name} onValueChange={setPicked} className='min-h-0 gap-4'>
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
              <ShownContext value={name === shown.name}>
                <div className={SETTINGS_ROWS}>{content}</div>
              </ShownContext>
            </Scrolling>
          </TabsContent>
        ))}
      </div>
    </Tabs>
  );
}
