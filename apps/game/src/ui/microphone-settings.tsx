import { cn } from 'cn';
import { Check, ChevronDown } from 'lucide-react';
import { useCallback, useEffect, useId, useRef, useState } from 'react';

import { Button } from '@/components/ui/button';
import { Popover, PopoverContent, PopoverTrigger } from '@/components/ui/popover';
import { setSettings, useStore } from '@/store';
import { microphone } from '@/voice/microphone';

import { WideRow } from './rows';

interface Device {
  id: string;
  name: string;
}

const USUAL: Device = { id: '', name: "Your device's default" };
/** What Chrome calls whichever ones the device uses, besides the microphones themselves. */
const ALIASES = ['', 'default', 'communications'];

/** The microphones there are. Browsers only tell once the player let the game use one. */
async function findDevices() {
  // It isn't there without a safe connection
  const media = navigator.mediaDevices as MediaDevices | undefined;
  const devices = (await media?.enumerateDevices()) ?? [];
  return devices
    .filter(({ kind, deviceId }) => kind === 'audioinput' && !ALIASES.includes(deviceId))
    .map(({ deviceId, label }): Device => ({ id: deviceId, name: label || 'Microphone' }));
}

/** How quickly the bar gets empty again, in bars per second, as there are gaps between words. */
const FALLS = 1.5;

/** Tries it out for as long as it shows, with the bar as full as the player is loud. */
function Loudness({ onFail, onOpen }: { onFail: () => void; onOpen: () => void }) {
  const bar = useRef<HTMLDivElement>(null);

  useEffect(() => {
    let isOver = false;
    microphone.test().then(
      () => isOver || onOpen(),
      () => isOver || onFail(),
    );
    let frame = 0;
    let before = 0;
    let level = 0;
    const update = (now: number) => {
      frame = requestAnimationFrame(update);
      const fallen = level - ((now - before) / 1000) * FALLS;
      before = now;
      level = Math.max(0, fallen, microphone.meter?.read(now).level ?? 0);
      if (bar.current) bar.current.style.scale = `${level} 1`;
    };
    frame = requestAnimationFrame(update);
    return () => {
      isOver = true;
      cancelAnimationFrame(frame);
      microphone.endTest();
    };
  }, [onFail, onOpen]);

  return <div ref={bar} className='size-full origin-left scale-x-0 rounded-full bg-primary' />;
}

/** Which microphone the player talks into, and whether it hears them. */
export function MicrophoneSettings({ disabled }: { disabled: boolean }) {
  const { microphoneId, noiseSuppression, echoCancellation } = useStore((state) => state.settings);
  const [devices, setDevices] = useState<Device[]>([]);
  const [open, setOpen] = useState(false);
  const [test, setTest] = useState<'off' | 'on' | 'failed'>('off');
  const meter = useRef<HTMLDivElement>(null);
  const group = useId();
  const look = useCallback(() => void findDevices().then(setDevices, () => {}), []);
  const fail = useCallback(() => setTest('failed'), []);
  const isTesting = test === 'on' && !disabled;

  useEffect(() => {
    look();
    const media = navigator.mediaDevices as MediaDevices | undefined;
    media?.addEventListener('devicechange', look);
    return () => media?.removeEventListener('devicechange', look);
  }, [look]);

  // The page of the settings stays when another one is open
  useEffect(() => {
    if (!isTesting) return;
    const timer = setInterval(() => {
      if (document.hidden || !meter.current?.checkVisibility({ visibilityProperty: true })) setTest('off');
    }, 250);
    return () => clearInterval(timer);
  }, [isTesting]);

  const picked = [USUAL, ...devices].find(({ id }) => id === microphoneId);
  // Until the browser tells its name, or while it's unplugged
  const options = picked ? [USUAL, ...devices] : [USUAL, { id: microphoneId, name: 'The one you picked' }, ...devices];
  return (
    <>
      <WideRow
        label='Microphone'
        about={devices.length ? undefined : 'Start the test below to see the ones you have.'}
        disabled={disabled}
      >
        <Popover open={open} onOpenChange={setOpen}>
          <PopoverTrigger asChild>
            <Button
              variant='outline'
              className='w-full min-w-0 justify-between font-semibold disabled:opacity-100'
              aria-label={`Microphone: ${picked?.name ?? 'the one you picked'}`}
              disabled={disabled}
            >
              <span className='truncate'>{picked?.name ?? 'The one you picked'}</span>
              <ChevronDown aria-hidden className='text-muted-foreground' />
            </Button>
          </PopoverTrigger>
          <PopoverContent
            data-pad
            role='radiogroup'
            aria-label='Microphone'
            className='grid w-(--radix-popover-trigger-width) grid-cols-1 p-1'
          >
            {options.map(({ id, name }) => (
              <label
                key={id}
                className='relative flex cursor-pointer items-center gap-2 rounded-sm px-2 py-1.5 text-sm font-semibold hover:bg-accent has-focus-visible:outline-3 has-focus-visible:outline-ring'
              >
                <input
                  type='radio'
                  name={group}
                  className='sr-only'
                  checked={id === microphoneId}
                  onChange={() => setSettings({ microphoneId: id })}
                  // Also the one that was picked before. The arrow keys only go through them.
                  onClick={({ detail }) => detail > 0 && setOpen(false)}
                />
                <span className='flex-1 wrap-anywhere'>{name}</span>
                <Check aria-hidden className={cn('size-4 shrink-0 text-primary', id !== microphoneId && 'invisible')} />
              </label>
            ))}
          </PopoverContent>
        </Popover>
      </WideRow>
      <WideRow
        label='Microphone test'
        about={
          test === 'failed'
            ? "There's no microphone, or your browser doesn't let the game use it."
            : "Talk and watch the bar. The test doesn't send your voice to anyone."
        }
        disabled={disabled}
      >
        <div className='flex items-center gap-3'>
          <div ref={meter} className='h-2 flex-1 overflow-hidden rounded-full bg-muted'>
            {isTesting && (
              // Opened anew for whatever changes how it sounds
              <Loudness key={`${microphoneId} ${noiseSuppression} ${echoCancellation}`} onFail={fail} onOpen={look} />
            )}
          </div>
          <Button
            variant='outline'
            size='sm'
            className='w-18 font-bold disabled:opacity-100'
            disabled={disabled}
            onClick={() => setTest(isTesting ? 'off' : 'on')}
          >
            {isTesting ? 'Stop' : 'Start'}
          </Button>
        </div>
      </WideRow>
    </>
  );
}
