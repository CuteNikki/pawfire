import { buzz, canVibrate } from '@/device';
import { DEAD_ZONE, FIELD_OF_VIEW, SPEED, VISIBILITY } from '@/settings';
import { setSettings, useStore } from '@/store';

import { usePadControls, useTouchControls, type Control } from './controls';
import { Key } from './key';
import { KeySettings } from './key-settings';
import { ResetPage } from './reset';
import { PickRow, Row, Rows, SliderRow, SwitchRow } from './rows';

/** How fast something goes, next to the usual. */
function Speed({ name, label }: { name: 'sensitivity' | 'padSensitivity' | 'zoomSpeed'; label: string }) {
  const speed = useStore((state) => state.settings[name]);
  return (
    <SliderRow
      label={label}
      text={`${speed}%`}
      min={SPEED.least}
      max={SPEED.most}
      step={SPEED.step}
      value={speed}
      onChange={(picked) => setSettings({ [name]: picked })}
    />
  );
}

/** What everything does that can't be changed. */
function ControlList({ controls }: { controls: readonly Control[] }) {
  return controls.map(([key, action]) => (
    <Row key={action} label={action}>
      {typeof key === 'string' ? <Key>{key}</Key> : <Key {...key} />}
    </Row>
  ));
}

function Vibration() {
  const vibration = useStore((state) => state.settings.vibration);
  return (
    <SwitchRow
      label='Vibration'
      value={vibration}
      onChange={(on) => {
        setSettings({ vibration: on });
        // What it feels like, which is nothing once it's off
        buzz();
      }}
    >
      When a fish bites, someone offers you food, or it's your turn in a game.
    </SwitchRow>
  );
}

/** What there is to a controller, once there is one. */
function PadSettings() {
  const controls = usePadControls();
  const { swapSticks, deadZone } = useStore((state) => state.settings);
  return (
    <Rows title='Controller'>
      <Speed name='padSensitivity' label='Sensitivity' />
      <SliderRow
        label='Dead zone'
        about='Ignores small movements of the sticks. More of it helps if you walk or turn without touching them.'
        text={`${deadZone}%`}
        min={DEAD_ZONE.least}
        max={DEAD_ZONE.most}
        step={DEAD_ZONE.step}
        value={deadZone}
        onChange={(picked) => setSettings({ deadZone: picked })}
      />
      <SwitchRow label='Swap sticks' value={swapSticks} onChange={(swapped) => setSettings({ swapSticks: swapped })}>
        Walk with the right one, and look around with the left one.
      </SwitchRow>
      <Vibration />
      <ControlList controls={controls} />
    </Rows>
  );
}

/** What there is on a touch screen to play with. */
function TouchSettings() {
  const { walkSide, stickPlace, alwaysRun, touchSize, touchVisibility } = useStore((state) => state.settings);
  const controls = useTouchControls();
  return (
    <Rows title='Stick and buttons'>
      <PickRow
        label='Walk with'
        about='The other thumb looks around and jumps.'
        names={{ left: 'Left thumb', right: 'Right thumb' }}
        options={['left', 'right']}
        value={walkSide}
        onChange={(picked) => setSettings({ walkSide: picked })}
      />
      <PickRow
        label='Stick position'
        about='It shows up where your thumb lands, or always stays in its corner.'
        names={{ thumb: 'At my thumb', corner: 'In the corner' }}
        options={['thumb', 'corner']}
        value={stickPlace}
        onChange={(picked) => setSettings({ stickPlace: picked })}
      />
      <PickRow
        label='Button size'
        about='Also for the stick.'
        names={{ small: 'Small', usual: 'Normal', large: 'Large' }}
        options={['small', 'usual', 'large']}
        value={touchSize}
        onChange={(picked) => setSettings({ touchSize: picked })}
      />
      <SliderRow
        label='Button visibility'
        about='Lower lets you see more of the game through them.'
        text={`${touchVisibility}%`}
        min={VISIBILITY.least}
        max={VISIBILITY.most}
        step={VISIBILITY.step}
        value={touchVisibility}
        onChange={(picked) => setSettings({ touchVisibility: picked })}
      />
      <SwitchRow label='Always run' value={alwaysRun} onChange={(always) => setSettings({ alwaysRun: always })}>
        You run as soon as the stick is pushed all the way. Push it less to walk.
      </SwitchRow>
      {canVibrate && <Vibration />}
      <ControlList controls={controls} />
    </Rows>
  );
}

/** How the player looks around, and what every key and button does. */
export function ControlsSettings() {
  const { fieldOfView, run, reverseLook } = useStore((state) => state.settings);
  const device = useStore((state) => state.device);
  const isTouch = device === 'touch';
  const hasPad = useStore((state) => state.hasPad);
  return (
    <>
      <Rows>
        <Speed name='sensitivity' label={isTouch ? 'Sensitivity' : 'Mouse sensitivity'} />
        <Speed name='zoomSpeed' label='Zoom speed' />
        <SliderRow
          label='Field of view'
          about='How much you see around you. More of it makes everything smaller.'
          text={`${fieldOfView}°`}
          min={FIELD_OF_VIEW.least}
          max={FIELD_OF_VIEW.most}
          value={fieldOfView}
          onChange={(picked) => setSettings({ fieldOfView: picked })}
        />
        {(!isTouch || hasPad) && (
          <PickRow
            label='Run'
            about='Hold the key all the time, or press it once to start and again to stop.'
            names={{ hold: 'Hold', toggle: 'Press once' }}
            options={['hold', 'toggle']}
            value={run}
            onChange={(picked) => setSettings({ run: picked })}
          />
        )}
        <SwitchRow
          label='Reverse up and down'
          value={reverseLook}
          onChange={(reversed) => setSettings({ reverseLook: reversed })}
        >
          Moving up looks down, and moving down looks up.
        </SwitchRow>
      </Rows>
      {hasPad && <PadSettings />}
      {isTouch && <TouchSettings />}
      {/* At the end, as it goes when they pick up something else */}
      {device === 'keys' && <KeySettings />}
      <ResetPage page='controls' name='Controls' />
    </>
  );
}
