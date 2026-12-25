import { useId } from 'react';

import { Switch } from '@/components/ui/switch';
import { QUALITIES, qualityOf, type Quality } from '@/settings';
import { setSettings, useStore } from '@/store';

import { Choices } from './options';

const QUALITY_NAMES: Record<Quality | 'custom', string> = {
  low: 'Low',
  medium: 'Medium',
  high: 'High',
  custom: 'Custom',
};
const AMOUNTS = { few: 'Few', some: 'Some', all: 'All' };
const TOGGLES = [
  ['clouds', 'Clouds'],
  ['outlines', 'Outlines'],
  ['animals', 'Animals'],
  ['showFps', 'Show FPS'],
] as const;

function Toggle({ label, value, onChange }: { label: string; value: boolean; onChange: (value: boolean) => void }) {
  const id = useId();
  return (
    <div className='flex items-center justify-between'>
      <label htmlFor={id} className='flex-1 cursor-pointer text-sm font-bold'>
        {label}
      </label>
      <Switch id={id} checked={value} onCheckedChange={onChange} />
    </div>
  );
}

/** How much there is to draw, and how well. Changes show right away, behind whatever this is in. */
export function GraphicsSettings() {
  const settings = useStore((state) => state.settings);

  return (
    <>
      <Choices
        label='Quality'
        names={QUALITY_NAMES}
        options={['low', 'medium', 'high']}
        value={qualityOf(settings) ?? 'custom'}
        onChange={(quality) => quality !== 'custom' && setSettings(QUALITIES[quality])}
      />
      <Choices
        label='Frame rate'
        names={{ 30: '30', 60: '60', all: 'Max' }}
        options={['30', '60', 'all']}
        value={settings.frames}
        onChange={(frames) => setSettings({ frames })}
      />
      <Choices
        label='Resolution'
        names={{ half: '50%', most: '75%', full: '100%', extra: '150%' }}
        options={['half', 'most', 'full', 'extra']}
        short
        value={settings.resolution}
        onChange={(resolution) => setSettings({ resolution })}
      />
      <Choices
        label='Lit lamps at once'
        names={{ 1: '1', 4: '4', 8: '8', 12: '12' }}
        options={['1', '4', '8', '12']}
        short
        value={settings.lamps}
        onChange={(lamps) => setSettings({ lamps })}
      />
      <Choices
        label='Shadows'
        names={{ off: 'Off', static: 'Static', simple: 'Simple', fine: 'Fine' }}
        options={['off', 'static', 'simple', 'fine']}
        short
        value={settings.shadows}
        onChange={(shadows) => setSettings({ shadows })}
      />
      <Choices
        label='Shadow distance'
        names={{ near: 'Near', usual: 'Normal', far: 'Far' }}
        options={['near', 'usual', 'far']}
        value={settings.shadowDistance}
        disabled={settings.shadows === 'off'}
        onChange={(shadowDistance) => setSettings({ shadowDistance })}
      />
      <Choices
        label='Plants'
        names={AMOUNTS}
        options={['few', 'some', 'all']}
        value={settings.plants}
        onChange={(plants) => setSettings({ plants })}
      />
      <Choices
        label='Particles'
        names={AMOUNTS}
        options={['few', 'some', 'all']}
        value={settings.particles}
        onChange={(particles) => setSettings({ particles })}
      />
      {TOGGLES.map(([key, label]) => (
        <Toggle key={key} label={label} value={settings[key]} onChange={(on) => setSettings({ [key]: on })} />
      ))}
    </>
  );
}
