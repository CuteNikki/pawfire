import { keepGraphics } from '@/quality';
import { QUALITIES, qualityOf, type Quality, type Settings } from '@/settings';
import { setSettings, useStore } from '@/store';

import { PickRow, Rows, SwitchRow } from './rows';

const QUALITY_NAMES: Record<Quality | 'custom', string> = {
  low: 'Low',
  medium: 'Medium',
  high: 'High',
  custom: 'Your own',
};
const AMOUNTS = { few: 'Few', some: 'Some', all: 'All' };
const SHOWN = [
  ['clouds', 'Clouds', null],
  ['outlines', 'Outlines', 'The dark lines around characters and things.'],
  ['animals', 'Animals', 'Birds, butterflies and other small ones. Players are always there.'],
] as const;

/** Whoever only wants to see how fast it is still gets the quality that suits their device. */
function choose(change: Partial<Settings>) {
  if (!('performance' in change)) keepGraphics();
  setSettings(change);
}

/** How much there is to draw, and how well. Changes show right away, behind whatever this is in. */
export function GraphicsSettings() {
  const settings = useStore((state) => state.settings);
  const quality = qualityOf(settings);

  return (
    <>
      <Rows>
        <PickRow
          label='Quality'
          about={quality ? 'Sets all the details below at once.' : 'You picked the details below yourself.'}
          names={QUALITY_NAMES}
          options={['low', 'medium', 'high']}
          value={quality ?? 'custom'}
          onChange={(picked) => picked !== 'custom' && choose(QUALITIES[picked])}
        />
        <PickRow
          label='Frame rate limit'
          about='A lower one saves battery.'
          names={{ 30: '30', 60: '60', all: 'None' }}
          options={['30', '60', 'all']}
          value={settings.frames}
          onChange={(frames) => choose({ frames })}
        />
        <PickRow
          label='Show performance'
          about='Counts your frames per second.'
          names={{ off: 'Off', fps: 'FPS', all: 'Details' }}
          options={['off', 'fps', 'all']}
          value={settings.performance}
          onChange={(performance) => choose({ performance })}
        />
      </Rows>
      <Rows title='Details'>
        <PickRow
          label='Resolution'
          about='Lower is less sharp, but runs faster.'
          names={{ half: '50%', most: '75%', full: '100%', extra: '150%' }}
          options={['half', 'most', 'full', 'extra']}
          value={settings.resolution}
          onChange={(resolution) => choose({ resolution })}
        />
        <PickRow
          label='Lantern lights'
          about='How many lanterns and torches light up their surroundings.'
          names={{ 1: '1', 4: '4', 8: '8', 12: '12' }}
          options={['1', '4', '8', '12']}
          value={settings.lamps}
          onChange={(lamps) => choose({ lamps })}
        />
        <PickRow
          label='Shadows'
          about='Static leaves out everyone and everything that moves.'
          names={{ off: 'Off', static: 'Static', simple: 'Simple', fine: 'Fine' }}
          options={['off', 'static', 'simple', 'fine']}
          value={settings.shadows}
          onChange={(shadows) => choose({ shadows })}
        />
        <PickRow
          label='Shadow distance'
          about='How far away from you there are shadows.'
          names={{ near: 'Near', usual: 'Normal', far: 'Far' }}
          options={['near', 'usual', 'far']}
          value={settings.shadowDistance}
          disabled={settings.shadows === 'off'}
          onChange={(shadowDistance) => choose({ shadowDistance })}
        />
        <PickRow
          label='Plants'
          about='Grass, flowers and bushes.'
          names={AMOUNTS}
          options={['few', 'some', 'all']}
          value={settings.plants}
          onChange={(plants) => choose({ plants })}
        />
        <PickRow
          label='Particles'
          about='Rain, snow, sparks and other small things in the air.'
          names={AMOUNTS}
          options={['few', 'some', 'all']}
          value={settings.particles}
          onChange={(particles) => choose({ particles })}
        />
        {SHOWN.map(([key, label, about]) => (
          <SwitchRow key={key} label={label} value={settings[key]} onChange={(on) => choose({ [key]: on })}>
            {about}
          </SwitchRow>
        ))}
      </Rows>
    </>
  );
}
