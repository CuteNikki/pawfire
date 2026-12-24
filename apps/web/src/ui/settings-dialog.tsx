import { useId, useRef, type ReactElement } from 'react';

import { Dialog, DialogContent, DialogTitle, DialogTrigger } from '@/components/ui/dialog';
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

/** How the game looks. Changes show right away, behind the dialog. */
export function SettingsDialog({ children }: { children: ReactElement }) {
  const settings = useStore((state) => state.settings);
  const clicked = useRef(false);

  return (
    <Dialog>
      <DialogTrigger asChild onClick={({ detail }) => (clicked.current = detail > 0)}>
        {children}
      </DialogTrigger>
      <DialogContent
        aria-describedby={undefined}
        // Arrows and letters are for the dialog while it's open
        data-keys
        // Back to the button for those who use the keyboard, and to the game for everyone else
        onCloseAutoFocus={(event) => clicked.current && event.preventDefault()}
      >
        <DialogTitle className='font-display text-2xl font-normal'>Graphics</DialogTitle>
        <Choices
          label='Quality'
          names={QUALITY_NAMES}
          options={['low', 'medium', 'high']}
          value={qualityOf(settings) ?? 'custom'}
          onChange={(quality) => quality !== 'custom' && setSettings(QUALITIES[quality])}
        />
        <Choices
          label='Resolution'
          names={{ half: '50 %', most: '75 %', full: '100 %' }}
          options={['half', 'most', 'full']}
          value={settings.resolution}
          onChange={(resolution) => setSettings({ resolution })}
        />
        <Choices
          label='Shadows'
          names={{ off: 'Off', simple: 'Simple', fine: 'Fine' }}
          options={['off', 'simple', 'fine']}
          value={settings.shadows}
          onChange={(shadows) => setSettings({ shadows })}
        />
        <Choices
          label='Plants'
          names={{ few: 'Few', some: 'Some', all: 'All' }}
          options={['few', 'some', 'all']}
          value={settings.plants}
          onChange={(plants) => setSettings({ plants })}
        />
        <Toggle label='Animals' value={settings.animals} onChange={(animals) => setSettings({ animals })} />
        <Toggle label='Show FPS' value={settings.showFps} onChange={(showFps) => setSettings({ showFps })} />
      </DialogContent>
    </Dialog>
  );
}
