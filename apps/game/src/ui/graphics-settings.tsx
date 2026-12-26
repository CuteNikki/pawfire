import { keepGraphics } from '@/quality';
import { QUALITIES, qualityOf, type Quality, type Settings } from '@/settings';
import { setSettings, useStore } from '@/store';

import { PickRow, Rows, SwitchRow } from './rows';

const QUALITY_NAMES: Record<Quality | 'custom', string> = {
  low: 'Low',
  medium: 'Medium',
  high: 'High',
  custom: 'Custom',
};
const AMOUNTS = { few: 'Few', some: 'Some', all: 'All' };
const SHOWN = [
  ['clouds', 'Clouds'],
  ['outlines', 'Outlines'],
  ['animals', 'Animals'],
] as const;

/** Whoever only wants to see how fast it is still gets the quality that suits their device. */
function choose(change: Partial<Settings>) {
  if (!('performance' in change)) keepGraphics();
  setSettings(change);
}

/** How much there is to draw, and how well. Changes show right away, behind whatever this is in. */
export function GraphicsSettings() {
  const settings = useStore((state) => state.settings);

  return (
    <>
      <Rows>
        <PickRow
          label='Quality'
          names={QUALITY_NAMES}
          options={['low', 'medium', 'high']}
          value={qualityOf(settings) ?? 'custom'}
          note={qualityOf(settings) ? undefined : QUALITY_NAMES.custom}
          onChange={(quality) => quality !== 'custom' && choose(QUALITIES[quality])}
        />
        <PickRow
          label='Frame rate'
          names={{ 30: '30', 60: '60', all: 'Max' }}
          options={['30', '60', 'all']}
          value={settings.frames}
          onChange={(frames) => choose({ frames })}
        />
        <PickRow
          label='Performance'
          names={{ off: 'Hidden', fps: 'FPS', all: 'Details' }}
          options={['off', 'fps', 'all']}
          value={settings.performance}
          onChange={(performance) => choose({ performance })}
        />
      </Rows>
      <Rows title='Details'>
        <PickRow
          label='Resolution'
          names={{ half: '50%', most: '75%', full: '100%', extra: '150%' }}
          options={['half', 'most', 'full', 'extra']}
          value={settings.resolution}
          onChange={(resolution) => choose({ resolution })}
        />
        <PickRow
          label='Lit lamps at once'
          names={{ 1: '1', 4: '4', 8: '8', 12: '12' }}
          options={['1', '4', '8', '12']}
          value={settings.lamps}
          onChange={(lamps) => choose({ lamps })}
        />
        <PickRow
          label='Shadows'
          names={{ off: 'Off', static: 'Static', simple: 'Simple', fine: 'Fine' }}
          options={['off', 'static', 'simple', 'fine']}
          value={settings.shadows}
          onChange={(shadows) => choose({ shadows })}
        />
        <PickRow
          label='Shadow distance'
          names={{ near: 'Near', usual: 'Normal', far: 'Far' }}
          options={['near', 'usual', 'far']}
          value={settings.shadowDistance}
          disabled={settings.shadows === 'off'}
          onChange={(shadowDistance) => choose({ shadowDistance })}
        />
        <PickRow
          label='Plants'
          names={AMOUNTS}
          options={['few', 'some', 'all']}
          value={settings.plants}
          onChange={(plants) => choose({ plants })}
        />
        <PickRow
          label='Particles'
          names={AMOUNTS}
          options={['few', 'some', 'all']}
          value={settings.particles}
          onChange={(particles) => choose({ particles })}
        />
        {SHOWN.map(([key, label]) => (
          <SwitchRow key={key} label={label} value={settings[key]} onChange={(on) => choose({ [key]: on })} />
        ))}
      </Rows>
    </>
  );
}
