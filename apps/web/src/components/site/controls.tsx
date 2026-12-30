import { cn } from 'cn';

import { TabsContent, TabsList, TabsTrigger } from '@/components/ui/tabs';
import { CONTROLS, type ControlRow } from '@/content/guide';

import { DeviceTabs } from './device-tabs';
import { Icon } from './icon';

const SHORT = { keyboard: 'Keyboard', controller: 'Controller', phone: 'Phone' };

/** Which one is there until someone picks one. All of them are in the page, which would jump if the right one only came later. */
const AT_FIRST = {
  keyboard: 'group-data-[picked=false]/tabs:pointer-coarse:hidden',
  controller: 'group-data-[picked=false]/tabs:hidden',
  phone: 'group-data-[picked=false]/tabs:not-pointer-coarse:hidden',
};

const Key = ({ children }: { children: string }) => (
  <kbd className='inline-block min-w-8 rounded-md border border-b-3 bg-background px-2 py-0.5 text-center font-sans text-[0.9375rem] leading-normal font-bold'>
    {children}
  </kbd>
);

const Row = ({ action, keys, playstation }: ControlRow) => (
  <tr className='border-b last:border-b-0'>
    <th scope='row' className='py-3 pr-5 pl-5 text-left align-top leading-snug font-medium'>
      {action}
    </th>
    <td className='w-[45%] py-2.5 pr-5 sm:w-[40%]'>
      <span className='flex flex-wrap items-center gap-1.5'>
        {keys.map((key) => (
          <Key key={key}>{key}</Key>
        ))}
        {playstation && (
          <>
            <span className='text-base text-muted-foreground'>or</span>
            {playstation.map((key) => (
              <Key key={key}>{key}</Key>
            ))}
          </>
        )}
      </span>
    </td>
  </tr>
);

/** What each key, button and thumb does. */
export const Controls = () => (
  <DeviceTabs>
    <TabsList aria-label='What you play with' className='max-xs:w-full'>
      {CONTROLS.map(({ id, icon }) => (
        <TabsTrigger key={id} value={id} className='max-xs:flex-1 max-xs:justify-center max-xs:px-2'>
          <Icon name={icon} className='max-sm:hidden' />
          {SHORT[id]}
        </TabsTrigger>
      ))}
    </TabsList>
    {CONTROLS.map(({ id, title, rows, note }) => (
      <TabsContent
        key={id}
        value={id}
        forceMount
        className={cn('mt-4 group-data-[picked=true]/tabs:data-[state=inactive]:hidden', AT_FIRST[id])}
      >
        <div className='overflow-hidden rounded-xl border bg-card'>
          <table className='w-full'>
            <caption className='sr-only'>{title}</caption>
            <tbody>
              {rows.map((row) => (
                <Row key={row.action} {...row} />
              ))}
            </tbody>
          </table>
        </div>
        <p className='mt-3 text-base text-muted-foreground'>{note}</p>
      </TabsContent>
    ))}
  </DeviceTabs>
);
