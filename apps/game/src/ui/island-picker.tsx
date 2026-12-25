import { Dices, Undo2 } from 'lucide-react';
import { useEffect, useId, useRef, useState } from 'react';

import { isLandSeed, landOf, newSeed } from '@campfire/shared';
import { Button } from '@/components/ui/button';
import { Input } from '@/components/ui/input';

import { IslandMap } from './island-map';
import { Sure } from './sure';

/** Digits of the largest seed. */
const LONGEST = 10;
/** How long nobody has to type before a seed counts, in ms. */
const SETTLED = 600;

function SeedField({ seed, onChange }: { seed: number; onChange: (seed: number) => void }) {
  const id = useId();
  const [typed, setTyped] = useState<string | null>(null);
  const pick = useRef(() => {});
  useEffect(() => {
    pick.current = () => {
      const wanted = Number(typed);
      if (typed && isLandSeed(wanted) && wanted !== seed) onChange(wanted);
    };
  });
  useEffect(() => {
    const timer = setTimeout(() => pick.current(), SETTLED);
    return () => clearTimeout(timer);
  }, [typed]);

  return (
    <div className='grid gap-2'>
      <label htmlFor={id} className='text-sm leading-normal font-bold'>
        Seed
      </label>
      <Input
        id={id}
        value={typed ?? `${seed}`}
        inputMode='numeric'
        maxLength={LONGEST}
        autoComplete='off'
        onChange={({ target }) => setTyped(target.value.replaceAll(/\D/g, ''))}
        onBlur={() => {
          pick.current();
          setTyped(null);
        }}
      />
      <p className='text-sm text-muted-foreground'>The same number always makes the same island.</p>
    </div>
  );
}

/**
 * Picks the island of a camp. For a camp that's there already, `onChange` only hears about it once the owner has said
 * that they're sure.
 */
export function IslandPicker({
  seed,
  isNew = false,
  onChange,
}: {
  seed: number;
  isNew?: boolean;
  onChange: (seed: number) => void;
}) {
  const [looked, setLooked] = useState(seed);
  const [asking, setAsking] = useState(false);
  const shown = isNew ? seed : looked;
  const isOther = shown !== seed;
  const show = (next: number) => {
    setAsking(false);
    if (isNew) onChange(next);
    else setLooked(next);
  };

  return (
    <>
      <IslandMap island={landOf({ seed: shown })} className='w-full' />
      <div className='grid content-start gap-4'>
        <div className='grid grid-cols-2 gap-2 *:font-bold'>
          <Button type='button' variant='outline' className={isNew ? 'col-span-2' : ''} onClick={() => show(newSeed())}>
            <Dices />
            Another one
          </Button>
          {!isNew && (
            <Button type='button' variant='outline' disabled={!isOther} onClick={() => show(seed)}>
              <Undo2 />
              Back to ours
            </Button>
          )}
        </div>
        <SeedField seed={shown} onChange={show} />
        {!isNew &&
          (asking && isOther ? (
            <Sure
              question={`Everyone at the camp goes to this island right away. To get the one from now back, keep its seed: ${seed}`}
              action='Switch'
              onNo={() => setAsking(false)}
              onYes={() => {
                setAsking(false);
                onChange(shown);
              }}
            />
          ) : (
            <Button type='button' className='font-bold' disabled={!isOther} onClick={() => setAsking(true)}>
              Use this island
            </Button>
          ))}
      </div>
    </>
  );
}
