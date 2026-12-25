import { useId } from 'react';

import { SPECIES, type Species } from '@campfire/shared';
import { SPECIES_NAMES } from '@/game/looks';
import { PRESETS } from '@/game/presets';

import { OptionGroup } from './options';
import { Picture } from './picture';

/** Faces to pick an animal by. */
export function Animals({
  label,
  value,
  onChange,
}: {
  label: string;
  value: Species;
  onChange: (species: Species) => void;
}) {
  const name = useId();
  return (
    <OptionGroup label={label} value={SPECIES_NAMES[value]}>
      <div className='grid grid-cols-7 gap-1.5'>
        {SPECIES.map((species) => (
          <label
            key={species}
            title={SPECIES_NAMES[species]}
            className='relative aspect-square cursor-pointer overflow-hidden rounded-full border-2 border-card bg-accent ring-2 ring-input transition-shadow hover:ring-ring has-checked:ring-3 has-checked:ring-primary has-focus-visible:outline-3 has-focus-visible:outline-offset-3 has-focus-visible:outline-ring'
          >
            <input
              type='radio'
              name={name}
              className='sr-only'
              aria-label={SPECIES_NAMES[species]}
              checked={species === value}
              onChange={() => onChange(species)}
            />
            {PRESETS[species][0] && <Picture look={PRESETS[species][0].look} />}
          </label>
        ))}
      </div>
    </OptionGroup>
  );
}
