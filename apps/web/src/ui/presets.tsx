import { Cat, Plus, X } from 'lucide-react';
import { useEffect, useState } from 'react';

import { sameLook, SPECIES, type Look } from '@campfire/shared';
import { Button } from '@/components/ui/button';
import { Popover, PopoverContent, PopoverTrigger } from '@/components/ui/popover';
import { SPECIES_NAMES } from '@/game/looks';
import { PRESETS } from '@/game/presets';
import { dropLook, keepLook, KEPT_LOOKS, setLook, useStore } from '@/store';

import { Choices } from './options';

/** The pictures taken so far, by what's on them. */
const pictures = new Map<string, string>();

function Picture({ look }: { look: Look }) {
  const key = JSON.stringify(look);
  const session = useStore((state) => state.session);
  const [, setTaken] = useState<string>();
  const picture = pictures.get(key);

  useEffect(() => {
    if (pictures.has(key)) return;
    let gone = false;
    void session?.takePicture(JSON.parse(key) as Look).then((taken) => {
      pictures.set(key, taken);
      if (!gone) setTaken(key);
    });
    return () => {
      gone = true;
    };
  }, [key, session]);

  return picture && <img src={picture} alt='' className='size-full' />;
}

function Character({ look, name }: { look: Look; name: string }) {
  const current = useStore((state) => sameLook(state.look, look));
  return (
    <button
      type='button'
      aria-label={name}
      title={name}
      aria-pressed={current}
      className='block aspect-square w-full cursor-pointer overflow-hidden rounded-full border-2 border-card bg-accent ring-2 ring-input transition-shadow outline-none hover:ring-ring focus-visible:outline-3 focus-visible:outline-offset-3 focus-visible:outline-ring aria-pressed:ring-3 aria-pressed:ring-primary'
      onClick={() => setLook(look)}
    >
      <Picture look={look} />
    </button>
  );
}

/** Some to start with, for one animal at a time: the one the player is, until they look at another. */
function Classics() {
  const [species, setSpecies] = useState(() => useStore.getState().look.species);
  return (
    <section className='grid gap-3'>
      <Choices label='Classics' options={SPECIES} names={SPECIES_NAMES} value={species} short onChange={setSpecies} />
      {/* Three rows for everyone, so nothing moves from one animal to the next. The rest scrolls. */}
      <ul
        key={species}
        className='-m-1 grid aspect-4/3 scrollbar-thin [scrollbar-color:var(--input)_transparent] [scrollbar-gutter:stable] grid-cols-4 content-start gap-3 overflow-y-auto overscroll-contain p-1'
      >
        {PRESETS[species].map(({ name, look }) => (
          <li key={name}>
            <Character look={look} name={name} />
          </li>
        ))}
      </ul>
    </section>
  );
}

/** Characters to pick from: the player's own, and some to start with. */
export function Presets() {
  const kept = useStore((state) => state.kept);
  const isKept = useStore((state) => state.kept.some((look) => sameLook(look, state.look)));

  return (
    <Popover>
      <PopoverTrigger asChild>
        <Button type='button' variant='outline' className='font-bold'>
          <Cat />
          Presets
        </Button>
      </PopoverTrigger>
      <PopoverContent
        side='top'
        align='start'
        sideOffset={8}
        collisionPadding={12}
        aria-label='Presets'
        // Arrows and letters are for the buttons while it's open
        data-keys
        data-pad='look'
        className='flex max-h-(--radix-popover-content-available-height) w-72 flex-col gap-4 overflow-y-auto overscroll-contain rounded-xl shadow-lg'
      >
        <section className='grid gap-3'>
          <h2 className='flex justify-between text-sm font-bold'>
            Yours
            <span className='text-muted-foreground tabular-nums'>
              {kept.length}/{KEPT_LOOKS}
            </span>
          </h2>
          <ul className='grid grid-cols-4 gap-3'>
            {kept.map((look, i) => (
              <li key={JSON.stringify(look)} className='relative'>
                <Character look={look} name={`Yours, number ${i + 1}`} />
                <Button
                  type='button'
                  variant='secondary'
                  size='icon'
                  className='absolute -top-1.5 -right-1.5 size-6 rounded-full border border-input bg-card'
                  aria-label={`Remove number ${i + 1}`}
                  title='Remove'
                  onClick={() => dropLook(look)}
                >
                  <X className='size-3.5' />
                </Button>
              </li>
            ))}
            {kept.length < KEPT_LOOKS && (
              <li>
                <Button
                  type='button'
                  variant='outline'
                  className='aspect-square h-auto w-full rounded-full border-2 border-dashed p-0'
                  aria-label='Save this character'
                  title={isKept ? 'This character is saved' : 'Save this character'}
                  disabled={isKept}
                  onClick={keepLook}
                >
                  <Plus />
                </Button>
              </li>
            )}
          </ul>
        </section>
        <Classics />
      </PopoverContent>
    </Popover>
  );
}
