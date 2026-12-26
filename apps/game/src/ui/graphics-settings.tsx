import { openBenchmark } from '@/benchmark/address';
import { Button } from '@/components/ui/button';
import { levelOf, LEVELS, QUALITIES, qualityOf, type Quality, type Settings } from '@/settings';
import { setSettings, useStore, USUAL_SETTINGS } from '@/store';

import { ResetPage } from './reset';
import { ButtonRow, PickRow, Rows, SwitchRow } from './rows';

const QUALITY_NAMES: Record<Quality | 'auto' | 'custom', string> = {
  auto: 'Auto',
  low: 'Low',
  medium: 'Medium',
  high: 'High',
  custom: 'Your own',
};
const SETS = 'Sets all the details below at once.';
const ABOUT: typeof QUALITY_NAMES = {
  auto: 'Changes the details below as you play, so the game runs smoothly.',
  low: SETS,
  medium: SETS,
  high: SETS,
  custom: 'You picked the details below yourself.',
};
const AMOUNTS = { few: 'Few', some: 'Some', all: 'All' };
const SHOWN = [
  ['clouds', 'Clouds', null],
  ['outlines', 'Outlines', 'The dark lines around characters and things.'],
  ['animals', 'Animals', 'Birds, butterflies and other small ones. Players are always there.'],
] as const;

/** Whoever picks any of it themselves keeps it that way. */
const choose = (change: Partial<Settings>) => setSettings({ autoQuality: false, ...change });
/** From the best there is on their device, and down from there if that's too much. */
const chooseAuto = () => setSettings({ autoQuality: true, ...LEVELS[levelOf(USUAL_SETTINGS) ?? 0] });

/** How much there is to draw, and how well. Changes show right away, behind whatever this is in. */
export function GraphicsSettings() {
  const settings = useStore((state) => state.settings);
  const quality = settings.autoQuality ? 'auto' : (qualityOf(settings) ?? 'custom');

  return (
    <>
      <Rows>
        <PickRow
          label='Quality'
          about={ABOUT[quality]}
          names={QUALITY_NAMES}
          options={['auto', 'low', 'medium', 'high']}
          value={quality}
          onChange={(picked) => {
            if (picked === 'auto') chooseAuto();
            else if (picked !== 'custom') choose(QUALITIES[picked]);
          }}
        />
        <PickRow
          label='Frame rate limit'
          about='A lower one saves battery.'
          names={{ 30: '30', 60: '60', all: 'None' }}
          options={['30', '60', 'all']}
          value={settings.frames}
          onChange={(frames) => setSettings({ frames })}
        />
        <PickRow
          label='Show performance'
          about='Counts your frames per second.'
          names={{ off: 'Off', fps: 'FPS', all: 'Details' }}
          options={['off', 'fps', 'all']}
          value={settings.performance}
          onChange={(performance) => setSettings({ performance })}
        />
        <ButtonRow
          label='Benchmark'
          button={
            <Button variant='outline' size='sm' className='w-18 shrink-0 font-bold' onClick={openBenchmark}>
              Open
            </Button>
          }
        >
          Tests how well the game runs on your device. You leave the camp for it.
        </ButtonRow>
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
      <ResetPage page='graphics' name='Graphics' />
    </>
  );
}
