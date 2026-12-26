import { SEASONS } from '@campfire/shared';
import { Button } from '@/components/ui/button';
import { isInMenu } from '@/party';
import { seasonWords } from '@/season-words';
import type { Settings } from '@/settings';
import { setSettings, useStore } from '@/store';

import { ResetPage } from './reset';
import { ButtonRow, PickRow, Rows, SwitchRow } from './rows';
import { useKeyName } from './use-key';

/** When there's an aurora to see. */
const DARK: readonly Settings['time'][] = ['sunset', 'night'];

/** How the player likes to see the world, whatever it's like at the camp. */
export function ViewSettings() {
  const { time, weather, season, aurora, brightness, colors, theme, textSize, names, lessMotion } = useStore(
    (state) => state.settings,
  );
  // There's nothing to hide before
  const isPlaying = !useStore(isInMenu);
  const device = useStore((state) => state.device);
  const key = useKeyName('photo');

  return (
    <>
      <Rows
        title='World'
        about={
          <p className='text-sm text-muted-foreground'>
            Only you see what you pick here. Camp keeps it the way it is for everyone.
          </p>
        }
      >
        <PickRow
          label='Time'
          names={{
            camp: 'Camp',
            sunrise: 'Sunrise',
            noon: 'Noon',
            evening: 'Evening',
            sunset: 'Sunset',
            night: 'Night',
          }}
          options={['camp', 'sunrise', 'noon', 'evening', 'sunset', 'night']}
          value={time}
          onChange={(picked) => setSettings({ time: picked })}
        />
        <PickRow
          label='Weather'
          names={{
            camp: 'Camp',
            clear: 'Clear',
            cloudy: 'Cloudy',
            rain: 'Rain',
            storm: 'Storm',
            fog: 'Fog',
            snow: 'Snow',
            blizzard: 'Blizzard',
          }}
          options={['camp', 'clear', 'cloudy', 'rain', 'storm', 'fog', 'snow', 'blizzard']}
          value={weather}
          onChange={(picked) => setSettings({ weather: picked })}
        />
        <PickRow
          label='Season'
          names={{ camp: 'Camp', ...seasonWords('name') }}
          options={['camp', ...SEASONS]}
          value={season}
          onChange={(picked) => setSettings({ season: picked })}
        />
        <PickRow
          label='Northern lights'
          about='On also makes it night, as they only show in the dark.'
          names={{ camp: 'Camp', on: 'On', off: 'Off' }}
          options={['camp', 'on', 'off']}
          value={aurora}
          onChange={(picked) =>
            setSettings({ aurora: picked, ...(picked === 'on' && !DARK.includes(time) && { time: 'night' }) })
          }
        />
      </Rows>
      <Rows title='Picture'>
        <PickRow
          label='Brightness'
          names={{ dim: 'Dim', usual: 'Normal', bright: 'Bright' }}
          options={['dim', 'usual', 'bright']}
          value={brightness}
          onChange={(picked) => setSettings({ brightness: picked })}
        />
        <PickRow
          label='Colors'
          names={{ soft: 'Soft', usual: 'Normal', vivid: 'Vivid' }}
          options={['soft', 'usual', 'vivid']}
          value={colors}
          onChange={(picked) => setSettings({ colors: picked })}
        />
      </Rows>
      <Rows title='Text and buttons'>
        <PickRow
          label='Menu colors'
          about='Automatic goes by your device.'
          names={{ system: 'Automatic', light: 'Light', dark: 'Dark' }}
          options={['system', 'light', 'dark']}
          value={theme}
          onChange={(picked) => setSettings({ theme: picked })}
        />
        <PickRow
          label='Text size'
          about='For the chat, and for names and speech bubbles above heads.'
          names={{ usual: 'Normal', large: 'Large', largest: 'Very large' }}
          options={['usual', 'large', 'largest']}
          value={textSize}
          onChange={(picked) => setSettings({ textSize: picked })}
        />
        <PickRow
          label='Names above heads'
          about='Friends also shows everyone in your party.'
          names={{ everyone: 'Everyone', friends: 'Friends', nobody: 'Nobody' }}
          options={['everyone', 'friends', 'nobody']}
          value={names}
          onChange={(picked) => setSettings({ names: picked })}
        />
        <SwitchRow label='Less motion' value={lessMotion} onChange={(on) => setSettings({ lessMotion: on })}>
          For when moving pictures make you feel sick. The camera moves calmly, lightning doesn't flicker, and menus
          open without animations.
        </SwitchRow>
        {isPlaying && (
          <ButtonRow
            label='Screenshot mode'
            button={
              <Button
                variant='outline'
                size='sm'
                className='shrink-0 font-bold'
                onClick={() => useStore.setState({ isPhoto: true })}
              >
                Hide all
              </Button>
            }
          >
            Hides all buttons, names and the chat.{' '}
            {device === 'touch'
              ? 'Tap the screen to bring them back.'
              : device === 'keys'
                ? `You can also press ${key} at any time.`
                : 'Open the menu to bring them back.'}
          </ButtonRow>
        )}
      </Rows>
      <ResetPage page='view' name='View' />
    </>
  );
}
