import { Dices, Undo2 } from 'lucide-react';
import { useEffect, useId, useRef, useState } from 'react';

import { ISLAND_SIZES, isLandSeed, landOf, newSeed, type CampDetails, type IslandSize } from '@campfire/shared';
import { Button } from '@/components/ui/button';
import { Input } from '@/components/ui/input';

import { IslandMap } from './island-map';
import { Choices } from './options';
import { Sure } from './sure';

type Picked = Pick<CampDetails, 'island' | 'seed'>;

const ISLAND_NAMES: Record<IslandSize, string> = { small: 'Small', medium: 'Medium', large: 'Large', huge: 'Huge' };
const ABOUT: Record<IslandSize, string> = {
  small: 'Everything is close by.',
  medium: 'With a lookout, a beach and a river.',
  large: 'With two docks, and smaller camps to find.',
  huge: "As big as everyone's island.",
};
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
      <p className='text-sm text-muted-foreground'>The same number always makes the same island, one of each size.</p>
    </div>
  );
}

/**
 * Picks the island of a camp. For a camp that's there already, `onChange` only hears about it once the owner has said
 * that they're sure.
 */
export function IslandPicker({
  picked,
  isNew = false,
  onChange,
}: {
  picked: Picked;
  isNew?: boolean;
  onChange: (picked: Picked) => void;
}) {
  const ours = { island: picked.island, seed: picked.seed };
  const [looked, setLooked] = useState<Picked>(ours);
  const [asking, setAsking] = useState(false);
  const shown = isNew ? ours : looked;
  const isOther = shown.seed !== ours.seed || shown.island !== ours.island;
  const show = (next: Picked) => {
    setAsking(false);
    if (isNew) onChange(next);
    else setLooked(next);
  };

  return (
    <>
      <IslandMap island={landOf(shown)} compares className='w-full' />
      <div className='grid content-start gap-4'>
        <div className='grid gap-2'>
          <Choices
            label='Size'
            names={ISLAND_NAMES}
            options={ISLAND_SIZES}
            short
            value={shown.island}
            onChange={(island) => show({ ...shown, island })}
          />
          <p className='text-sm text-muted-foreground'>{ABOUT[shown.island]}</p>
        </div>
        <div className='grid grid-cols-2 gap-2 *:font-bold'>
          <Button
            type='button'
            variant='outline'
            className={isNew ? 'col-span-2' : ''}
            onClick={() => show({ ...shown, seed: newSeed() })}
          >
            <Dices />
            Another one
          </Button>
          {!isNew && (
            <Button type='button' variant='outline' disabled={!isOther} onClick={() => show(ours)}>
              <Undo2 />
              Back to ours
            </Button>
          )}
        </div>
        <SeedField seed={shown.seed} onChange={(seed) => show({ ...shown, seed })} />
        {!isNew &&
          (asking && isOther ? (
            <Sure
              question={`Everyone at the camp goes to this island right away. To get the one from now back, keep its seed: ${ours.seed}, ${ISLAND_NAMES[ours.island].toLowerCase()}`}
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
