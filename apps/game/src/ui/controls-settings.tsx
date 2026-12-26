import { Slider } from '@/components/ui/slider';
import { FIELD_OF_VIEW, SENSITIVITY } from '@/settings';
import { setSettings, useStore } from '@/store';

import { useControls } from './controls';
import { Key } from './key';
import { Choices, OptionGroup } from './options';

/** How the player looks around, and what every key and button does. */
export function ControlsSettings() {
  const { sensitivity, fieldOfView, walkSide } = useStore((state) => state.settings);
  const isTouch = useStore((state) => state.device === 'touch');
  const { first, more } = useControls();
  const percent = `${sensitivity}%`;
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
      <OptionGroup label='Sensitivity' value={percent}>
        <Slider
          aria-label='Sensitivity'
          aria-valuetext={percent}
          min={SENSITIVITY.least}
          max={SENSITIVITY.most}
          step={SENSITIVITY.step}
          value={[sensitivity]}
          onValueChange={([picked = SENSITIVITY.usual]) => setSettings({ sensitivity: picked })}
        />
      </OptionGroup>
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
      <dl className='grid gap-x-8 gap-y-1.5 text-sm @lg:col-span-full @lg:grid-cols-2'>
        {[...first, ...more].map(([key, action]) => (
          <div key={action} className='flex items-center justify-between gap-4'>
            <dd className='order-last'>{typeof key === 'string' ? <Key>{key}</Key> : <Key {...key} />}</dd>
            <dt className='font-bold'>{action}</dt>
          </div>
        ))}
      </dl>
    </>
  );
}
