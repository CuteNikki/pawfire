import { cn } from 'cn';
import { Fragment, type ReactNode } from 'react';

import { TabsContent, TabsList, TabsTrigger } from '@/components/ui/tabs';
import { CONTROLS, type ButtonRow, type ControlRow, type TouchRow } from '@/content/guide';

import { Icon } from '../parts/icon';
import { DeviceTabs } from './device-tabs';
import { ButtonIcon, CONTROLLERS, GestureIcon, Key, TouchButton } from './prompt';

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

const KeyTable = ({ rows }: { rows: readonly ControlRow[] }) => (
  <tbody>
    {rows.map(({ action, keys }) => (
      <Row key={action} action={action}>
        <td className='w-[45%] py-2.5 pr-5 leading-snug max-xs:w-[49%] max-xs:pr-2 sm:w-[40%]'>
          <span className='flex flex-wrap items-center gap-1.5 max-xs:gap-1'>
            {keys.map((names) => (
              <Keys key={names} names={names} />
            ))}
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

/** The game says how many are there next to this one. */
const PLAYERS = { icon: 'Users', count: 4 };

const TouchTable = ({ rows }: { rows: readonly TouchRow[] }) => (
  <tbody>
    {rows.map((row) => (
      <Row key={row.action} action={row.action}>
        <td className='w-[45%] py-2 pr-5 leading-snug text-muted-foreground max-xs:w-[52%] max-xs:pr-3 sm:w-[40%]'>
          <span className='flex items-center gap-2.5 max-xs:gap-2'>
            {/* As wide for each, so that the words are below each other */}
            <span className='flex w-13 shrink-0 justify-center text-foreground'>
              {'icon' in row ? (
                <TouchButton look={row.look} isWide={row.icon === PLAYERS.icon}>
                  <Icon name={row.icon} className='size-4' strokeWidth={2.5} />
                  {row.icon === PLAYERS.icon && <span aria-hidden>{PLAYERS.count}</span>}
                </TouchButton>
              ) : (
                <GestureIcon gesture={row.gesture} isLeft={row.isLeft} />
              )}
            </span>
            <span>
              {'icon' in row && <span className='sr-only'>{row.look}, </span>}
              {row.where}
            </span>
          </span>
        </td>
      </Row>
    ))}
  </tbody>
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
            ) : table.id === 'phone' ? (
              <TouchTable rows={table.rows} />
            ) : (
              <KeyTable rows={table.rows} />
            )}
          </table>
        </div>
        <p className='mt-3 text-base text-muted-foreground'>{table.note}</p>
      </TabsContent>
    ))}
  </DeviceTabs>
);
