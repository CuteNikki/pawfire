import { cn } from 'cn';
import { Fragment, type ReactNode } from 'react';

import { TabsContent, TabsList, TabsTrigger } from '@/components/ui/tabs';
import { CONTROLS, type ButtonRow, type ControlRow } from '@/content/guide';

import { DeviceTabs } from './device-tabs';
import { Icon } from './icon';
import { ButtonIcon, CONTROLLERS, Key } from './prompt';

const SHORT = { keyboard: 'Keyboard', controller: 'Controller', phone: 'Phone' };

/** Which one is there until someone picks one. All of them are in the page, which would jump if the right one only came later. */
const AT_FIRST = {
  keyboard: 'group-data-[picked=false]/tabs:pointer-coarse:hidden',
  controller: 'group-data-[picked=false]/tabs:hidden',
  phone: 'group-data-[picked=false]/tabs:not-pointer-coarse:hidden',
};

/** Something like "1 to 6" is two keys. */
const Keys = ({ names }: { names: string }) =>
  names.split(' to ').map((name, i) => (
    <Fragment key={name}>
      {i > 0 && <span className='text-base text-muted-foreground'>to</span>}
      <Key name={name} />
    </Fragment>
  ));

const Row = ({ action, children }: { action: string; children: ReactNode }) => (
  <tr className='border-b last:border-b-0'>
    <th scope='row' className='py-3 pr-5 pl-5 text-left leading-snug font-medium max-xs:pr-2 max-xs:pl-4'>
      {action}
    </th>
    {children}
  </tr>
);

const KeyTable = ({ rows, areWords }: { rows: readonly ControlRow[]; areWords: boolean }) => (
  <tbody>
    {rows.map(({ action, keys }) => (
      <Row key={action} action={action}>
        <td className='w-[45%] py-2.5 pr-5 leading-snug max-xs:w-[49%] max-xs:pr-2 sm:w-[40%]'>
          <span className='flex flex-wrap items-center gap-1.5 max-xs:gap-1'>
            {areWords ? keys.join(', ') : keys.map((names) => <Keys key={names} names={names} />)}
          </span>
        </td>
      </Row>
    ))}
  </tbody>
);

const ButtonTable = ({ rows }: { rows: readonly ButtonRow[] }) => (
  <>
    <thead>
      <tr className='border-b text-[0.9375rem] text-muted-foreground'>
        <th scope='col'>
          <span className='sr-only'>What it does</span>
        </th>
        {CONTROLLERS.map((controller) => (
          <th key={controller} scope='col' className='w-28 py-2 text-center font-medium max-xs:w-0 max-xs:px-2'>
            {controller}
          </th>
        ))}
      </tr>
    </thead>
    <tbody>
      {rows.map(({ action, button }) => (
        <Row key={action} action={action}>
          {CONTROLLERS.map((controller) => (
            <td key={controller} className='py-2.5'>
              <span className='flex justify-center'>
                <ButtonIcon controller={controller} button={button} />
              </span>
            </td>
          ))}
        </Row>
      ))}
    </tbody>
  </>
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
    {CONTROLS.map((table) => (
      <TabsContent
        key={table.id}
        value={table.id}
        forceMount
        className={cn('mt-4 group-data-[picked=true]/tabs:data-[state=inactive]:hidden', AT_FIRST[table.id])}
      >
        <div className='overflow-hidden rounded-xl border bg-card'>
          <table className='w-full'>
            <caption className='sr-only'>{table.title}</caption>
            {table.id === 'controller' ? (
              <ButtonTable rows={table.rows} />
            ) : (
              <KeyTable rows={table.rows} areWords={table.id === 'phone'} />
            )}
          </table>
        </div>
        <p className='mt-3 text-base text-muted-foreground'>{table.note}</p>
      </TabsContent>
    ))}
  </DeviceTabs>
);
