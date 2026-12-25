import { Slider } from '@/components/ui/slider';
import { FIELD_OF_VIEW, SENSITIVITY } from '@/settings';
import { setSettings, useStore } from '@/store';

import { CONTROLS } from './controls';
import { Key } from './key';
import { OptionGroup } from './options';

/** How the player looks around, and what every key and button does. */
export function ControlsSettings() {
  const { sensitivity, fieldOfView } = useStore((state) => state.settings);
  const { first, more } = CONTROLS[useStore((state) => state.device)];
  const percent = `${sensitivity}%`;
  const degrees = `${fieldOfView}°`;
  return (
    <>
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
