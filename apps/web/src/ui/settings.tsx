import { Tabs, TabsContent, TabsList, TabsTrigger } from '@/components/ui/tabs';
import { useStore } from '@/store';

import { CONTROLS } from './controls';
import { GraphicsSettings } from './graphics-settings';
import { Key } from './key';
import { ViewSettings } from './view-settings';

function ControlsList() {
  const { first, more } = CONTROLS[useStore((state) => state.device)];
  return (
    <dl className='grid gap-x-8 gap-y-1.5 text-sm sm:col-span-full sm:grid-cols-2'>
      {[...first, ...more].map(([key, action]) => (
        <div key={action} className='flex items-center justify-between gap-4'>
          <dd className='order-last'>{typeof key === 'string' ? <Key>{key}</Key> : <Key {...key} />}</dd>
          <dt className='font-bold'>{action}</dt>
        </div>
      ))}
    </dl>
  );
}

const TABS = [
  { name: 'Graphics', content: <GraphicsSettings /> },
  { name: 'View', content: <ViewSettings /> },
  { name: 'Controls', content: <ControlsList /> },
];

/** For what they're in: they scroll on their own, below its title. */
export const SETTINGS_SIZE = 'flex flex-col sm:max-w-2xl';

/** All the settings there are, the same before joining and while playing. */
export function SettingsTabs() {
  return (
    <Tabs defaultValue='Graphics' className='min-h-0 gap-4'>
      <TabsList className='w-full'>
        {TABS.map(({ name }) => (
          <TabsTrigger key={name} value={name} className='font-bold'>
            {name}
          </TabsTrigger>
        ))}
      </TabsList>
      {/* All in one place, so it never changes size. With room for the lines around what has the focus */}
      <div className='-mx-1 -my-1 -mr-4 grid min-h-0 scrollbar-thin [scrollbar-color:var(--input)_transparent] scrollbar-gutter-stable grid-cols-1 overflow-y-auto overscroll-contain p-1'>
        {TABS.map(({ name, content }) => (
          <TabsContent
            key={name}
            value={name}
            forceMount
            className='col-start-1 row-start-1 grid min-w-0 content-start gap-x-8 gap-y-4 data-[state=inactive]:invisible sm:grid-cols-2'
          >
            {content}
          </TabsContent>
        ))}
      </div>
    </Tabs>
  );
}
