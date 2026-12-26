import { Slider } from '@/components/ui/slider';
import { buzz, canVibrate } from '@/device';
import { DEAD_ZONE, FIELD_OF_VIEW, SPEED, VISIBILITY } from '@/settings';
import { setSettings, useStore } from '@/store';

import { usePadControls, useTouchControls, type Control } from './controls';
import { Key } from './key';
import { KeySettings } from './key-settings';
import { Choices, OptionGroup, Toggle } from './options';
import { SETTINGS_ROWS } from './settings-rows';

/** How fast something goes, next to the usual. */
function Speed({ name, label }: { name: 'sensitivity' | 'padSensitivity' | 'zoomSpeed'; label: string }) {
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

function Vibration() {
  const vibration = useStore((state) => state.settings.vibration);
  return (
    <Toggle
      label='Vibration'
      value={vibration}
      onChange={(on) => {
        setSettings({ vibration: on });
        // What it feels like, which is nothing once it's off
        buzz();
      }}
    >
      When a fish bites, someone offers you food, or it's your turn in a game.
    </Toggle>
  );
}

function DeadZone() {
  const deadZone = useStore((state) => state.settings.deadZone);
  const percent = `${deadZone}%`;
  return (
    <OptionGroup label='Dead zone' value={percent}>
      <Slider
        aria-label='Dead zone'
        aria-valuetext={percent}
        min={DEAD_ZONE.least}
        max={DEAD_ZONE.most}
        step={DEAD_ZONE.step}
        value={[deadZone]}
        onValueChange={([picked = DEAD_ZONE.usual]) => setSettings({ deadZone: picked })}
      />
      <p className='mt-1.5 text-sm text-muted-foreground'>
        More of it helps if you walk or turn without touching the sticks.
      </p>
    </OptionGroup>
  );
}

/** What there is to a controller, once there is one. */
function PadSettings() {
  const controls = usePadControls();
  const swapSticks = useStore((state) => state.settings.swapSticks);
  return (
    <section aria-labelledby='pad-settings' className='grid gap-3 @lg:col-span-full'>
      <h3 id='pad-settings' className='font-bold'>
        Controller
      </h3>
      <div className={SETTINGS_ROWS}>
        <Speed name='padSensitivity' label='Sensitivity' />
        <DeadZone />
        <Toggle label='Swap sticks' value={swapSticks} onChange={(swapped) => setSettings({ swapSticks: swapped })}>
          Walk with the right one, and look around with the left one.
        </Toggle>
        <Vibration />
        <ControlList controls={controls} />
      </div>
    </section>
  );
}

/** What there is on a touch screen to play with. */
function TouchSettings() {
  const { walkSide, stickPlace, alwaysRun, touchSize, touchVisibility } = useStore((state) => state.settings);
  const { first, more } = useTouchControls();
  const visibility = `${touchVisibility}%`;
  return (
    <section aria-labelledby='touch-settings' className='grid gap-3 @lg:col-span-full'>
      <h3 id='touch-settings' className='font-bold'>
        Stick and buttons
      </h3>
      <div className={SETTINGS_ROWS}>
        <Choices
          label='Walk with'
          names={{ left: 'Left thumb', right: 'Right thumb' }}
          options={['left', 'right']}
          value={walkSide}
          onChange={(picked) => setSettings({ walkSide: picked })}
        />
        <Choices
          label='Stick'
          names={{ thumb: 'Comes to you', corner: 'Stays there' }}
          options={['thumb', 'corner']}
          value={stickPlace}
          onChange={(picked) => setSettings({ stickPlace: picked })}
        />
        <Choices
          label='Size'
          names={{ small: 'Small', usual: 'Usual', large: 'Large' }}
          options={['small', 'usual', 'large']}
          value={touchSize}
          onChange={(picked) => setSettings({ touchSize: picked })}
        />
        <OptionGroup label='Visibility' value={visibility}>
          <Slider
            aria-label='Visibility'
            aria-valuetext={visibility}
            min={VISIBILITY.least}
            max={VISIBILITY.most}
            step={VISIBILITY.step}
            value={[touchVisibility]}
            onValueChange={([picked = VISIBILITY.usual]) => setSettings({ touchVisibility: picked })}
          />
        </OptionGroup>
        <Toggle label='Always run' value={alwaysRun} onChange={(always) => setSettings({ alwaysRun: always })}>
          As soon as the stick is pushed all the way. Push it less to walk.
        </Toggle>
        {canVibrate && <Vibration />}
        <ControlList controls={[...first, ...more]} />
      </div>
    </section>
  );
}

/** How the player looks around, and what every key and button does. */
export function ControlsSettings() {
  const { fieldOfView, run, reverseLook } = useStore((state) => state.settings);
  const device = useStore((state) => state.device);
  const isTouch = device === 'touch';
  const hasPad = useStore((state) => state.hasPad);
  const degrees = `${fieldOfView}°`;
  return (
    <>
      <Speed name='sensitivity' label={isTouch ? 'Sensitivity' : 'Mouse sensitivity'} />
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
      {(!isTouch || hasPad) && (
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
      {hasPad && <PadSettings />}
      {isTouch && <TouchSettings />}
      {/* At the end, as it goes when they pick up something else */}
      {device === 'keys' && <KeySettings />}
    </>
  );
}
