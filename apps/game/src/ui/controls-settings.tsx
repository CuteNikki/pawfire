import { Slider } from '@/components/ui/slider';
import { FIELD_OF_VIEW, SPEED } from '@/settings';
import { setSettings, useStore } from '@/store';

import { usePadControls, useTouchControls, type Control } from './controls';
import { Key } from './key';
import { KeySettings } from './key-settings';
import { Choices, OptionGroup, Toggle } from './options';

/** How fast something goes, next to the usual. */
function Speed({ name, label }: { name: 'sensitivity' | 'zoomSpeed'; label: string }) {
  const speed = useStore((state) => state.settings[name]);
  const percent = `${speed}%`;
  return (
    <OptionGroup label={label} value={percent}>
      <Slider
        aria-label={label}
        aria-valuetext={percent}
        min={SPEED.least}
        max={SPEED.most}
        step={SPEED.step}
        value={[speed]}
        onValueChange={([picked = SPEED.usual]) => setSettings({ [name]: picked })}
      />
    </OptionGroup>
  );
}

/** What everything does that can't be changed. */
function ControlList({ controls }: { controls: readonly Control[] }) {
  return (
    <dl className='grid gap-x-8 gap-y-1.5 text-sm @lg:col-span-full @lg:grid-cols-2'>
      {controls.map(([key, action]) => (
        <div key={action} className='flex items-center justify-between gap-4'>
          <dd className='order-last'>{typeof key === 'string' ? <Key>{key}</Key> : <Key {...key} />}</dd>
          <dt className='font-bold'>{action}</dt>
        </div>
      ))}
    </dl>
  );
}

/** How the player looks around, and what every key and button does. */
export function ControlsSettings() {
  const { fieldOfView, walkSide, run, reverseLook } = useStore((state) => state.settings);
  const device = useStore((state) => state.device);
  const isTouch = device === 'touch';
  const pad = usePadControls();
  const touch = useTouchControls();
  const degrees = `${fieldOfView}°`;
  return (
    <>
      {isTouch && (
        <Choices
          label='Walk with'
          names={{ left: 'Left thumb', right: 'Right thumb' }}
          options={['left', 'right']}
          value={walkSide}
          onChange={(picked) => setSettings({ walkSide: picked })}
        />
      )}
      <Speed name='sensitivity' label='Sensitivity' />
      <Speed name='zoomSpeed' label='Zoom speed' />
      <OptionGroup label='Field of view' value={degrees}>
        <Slider
          aria-label='Field of view'
          aria-valuetext={degrees}
          min={FIELD_OF_VIEW.least}
          max={FIELD_OF_VIEW.most}
          value={[fieldOfView]}
          onValueChange={([picked = FIELD_OF_VIEW.usual]) => setSettings({ fieldOfView: picked })}
        />
      </OptionGroup>
      {!isTouch && (
        <Choices
          label='Run'
          names={{ hold: 'Hold', toggle: 'Press once' }}
          options={['hold', 'toggle']}
          value={run}
          onChange={(picked) => setSettings({ run: picked })}
        />
      )}
      <Toggle
        label='Reverse up and down'
        value={reverseLook}
        onChange={(reversed) => setSettings({ reverseLook: reversed })}
      >
        Moving up looks down, and moving down looks up.
      </Toggle>
      {device === 'keys' && <KeySettings />}
      {device === 'pad' && <ControlList controls={pad} />}
      {isTouch && <ControlList controls={[...touch.first, ...touch.more]} />}
    </>
  );
}
