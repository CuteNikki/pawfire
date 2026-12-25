import { Slider } from '@/components/ui/slider';
import { FIELD_OF_VIEW, type Settings } from '@/settings';
import { setSettings, useStore } from '@/store';

import { Choices, OptionGroup } from './options';

/** When there's an aurora to see. */
const DARK: readonly Settings['time'][] = ['sunset', 'night'];

/** How the player likes to see the world, whatever it's like at the camp. */
export function ViewSettings() {
  const { time, weather, season, aurora, brightness, colors, theme, fieldOfView } = useStore((state) => state.settings);

  const degrees = `${fieldOfView}°`;

  return (
    <>
      <p className='text-sm text-muted-foreground sm:col-span-full'>
        Only you see these. The time, weather and season at the camp stay as they are.
      </p>
      <Choices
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
      <Choices
        label='Weather'
        names={{
          camp: 'Camp',
          clear: 'Clear',
          cloudy: 'Cloudy',
          rain: 'Rain',
          storm: 'Storm',
          fog: 'Fog',
          snow: 'Snow',
        }}
        options={['camp', 'clear', 'cloudy', 'rain', 'storm', 'fog', 'snow']}
        short
        value={weather}
        onChange={(picked) => setSettings({ weather: picked })}
      />
      <Choices
        label='Season'
        names={{
          camp: 'Camp',
          spring: 'Spring',
          summer: 'Summer',
          fall: 'Fall',
          winter: 'Winter',
          christmas: 'Christmas',
        }}
        options={['camp', 'spring', 'summer', 'fall', 'winter', 'christmas']}
        value={season}
        onChange={(picked) => setSettings({ season: picked })}
      />
      <Choices
        label='Aurora'
        names={{ camp: 'Camp', on: 'On', off: 'Off' }}
        options={['camp', 'on', 'off']}
        value={aurora}
        onChange={(picked) =>
          setSettings({ aurora: picked, ...(picked === 'on' && !DARK.includes(time) && { time: 'night' }) })
        }
      />
      <Choices
        label='Brightness'
        names={{ dim: 'Dim', usual: 'Normal', bright: 'Bright' }}
        options={['dim', 'usual', 'bright']}
        value={brightness}
        onChange={(picked) => setSettings({ brightness: picked })}
      />
      <Choices
        label='Colors'
        names={{ soft: 'Soft', usual: 'Normal', vivid: 'Vivid' }}
        options={['soft', 'usual', 'vivid']}
        value={colors}
        onChange={(picked) => setSettings({ colors: picked })}
      />
      <Choices
        label='Menus'
        names={{ system: 'Automatic', light: 'Light', dark: 'Dark' }}
        options={['system', 'light', 'dark']}
        value={theme}
        onChange={(picked) => setSettings({ theme: picked })}
      />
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
    </>
  );
}
