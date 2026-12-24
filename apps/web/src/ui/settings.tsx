import { Tabs, TabsContent, TabsList, TabsTrigger } from '@/components/ui/tabs';
import { useStore } from '@/store';

import { CONTROLS } from './controls';
import { GraphicsSettings } from './graphics-settings';
import { Key } from './key';

function ControlsList() {
  const { first, more } = CONTROLS[useStore((state) => state.device)];
  return (
    <dl className='flex flex-col gap-1.5 text-sm'>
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
  { name: 'Controls', content: <ControlsList /> },
];

/** All the settings there are, the same before joining and while playing. */
export function SettingsTabs() {
  return (
    <Tabs defaultValue='Graphics' className='gap-4'>
      <TabsList className='w-full'>
        {TABS.map(({ name }) => (
          <TabsTrigger key={name} value={name} className='font-bold'>
            {name}
          </TabsTrigger>
        ))}
      </TabsList>
      {/* All in one place, so it never changes size */}
      <div className='grid grid-cols-1'>
        {TABS.map(({ name, content }) => (
          <TabsContent
            key={name}
            value={name}
            forceMount
            className='col-start-1 row-start-1 flex min-w-0 flex-col gap-4 data-[state=inactive]:invisible'
          >
            {content}
          </TabsContent>
        ))}
      </div>
    </Tabs>
  );
}
