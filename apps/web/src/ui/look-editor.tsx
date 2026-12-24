import { useEffect, useState } from 'react';

import {
  BLUSHES,
  BROWS,
  CHEEKS,
  CLOTH_PATTERNS,
  CLOTHES,
  CLOTHS,
  COATS,
  EYE_SHAPES,
  EYES,
  HATS,
  LASHES,
  MOUTHS,
  NECKWEAR,
  NOSES,
  PATTERNS,
  SPECIES,
  WHISKERS,
  type Clothes,
  type ClothPattern,
  type Hat,
  type Neckwear,
} from '@campfire/shared';
import { Tabs, TabsContent, TabsList, TabsTrigger } from '@/components/ui/tabs';
import {
  BLUSH_PAINTS,
  BROW_NAMES,
  CHEEK_NAMES,
  CLOTH_PAINTS,
  CLOTH_PATTERN_NAMES,
  CLOTHES_NAMES,
  COAT_PAINTS,
  EYE_PAINTS,
  EYE_SHAPE_NAMES,
  HAT_NAMES,
  LASH_NAMES,
  MARKED,
  MOUTH_NAMES,
  NECK_NAMES,
  NOSE_PAINTS,
  PATTERN_NAMES,
  PRINTED_HATS,
  SPECIES_NAMES,
  WHISKER_NAMES,
} from '@/game/looks';
import { setClothes, setEyes, setHat, setLook, setSpecies, useStore } from '@/store';

import { Choices, Swatches } from './options';

const FLOATIE = 'Floatie';

/** Whether anything on it has the color of the print. */
const hasMark = (kind: Hat | Clothes | Neckwear, pattern: ClothPattern, printed = kind !== 'none') =>
  (printed && pattern !== 'plain') || (MARKED as readonly string[]).includes(kind);

export function LookEditor() {
  const look = useStore((state) => state.look);
  const session = useStore((state) => state.session);
  const [tab, setTab] = useState('Coat');

  // They only see it on their character otherwise once they take one at the dock
  useEffect(() => {
    if (tab !== FLOATIE) return;
    session?.tryFloatie(true);
    return () => session?.tryFloatie(false);
  }, [session, tab]);

  const tabs = [
    {
      name: 'Coat',
      content: (
        <>
          <Choices
            label='Animal'
            options={SPECIES}
            names={SPECIES_NAMES}
            value={look.species}
            short
            onChange={setSpecies}
          />
          <Swatches
            label='Color'
            options={COATS}
            paints={COAT_PAINTS}
            value={look.coat}
            onChange={(coat) => setLook({ coat })}
          />
          <Choices
            label='Pattern'
            options={PATTERNS}
            names={PATTERN_NAMES}
            value={look.pattern}
            short
            onChange={(pattern) => setLook({ pattern })}
          />
          <Swatches
            label='Pattern color'
            options={COATS}
            paints={COAT_PAINTS}
            value={look.mark}
            disabled={look.pattern === 'plain'}
            onChange={(mark) => setLook({ mark })}
          />
          <Swatches
            label='Ears and toe beans'
            options={NOSES}
            paints={NOSE_PAINTS}
            value={look.beans}
            onChange={(beans) => setLook({ beans })}
          />
        </>
      ),
    },
    {
      name: 'Eyes',
      content: (
        <>
          <Choices
            label='Shape'
            options={EYE_SHAPES}
            names={EYE_SHAPE_NAMES}
            value={look.eyeShape}
            onChange={(eyeShape) => setLook({ eyeShape })}
          />
          <Swatches label='Color' options={EYES} paints={EYE_PAINTS} value={look.eyes} onChange={setEyes} />
          <Swatches
            label='Other eye'
            options={EYES}
            paints={EYE_PAINTS}
            value={look.otherEye}
            onChange={(otherEye) => setLook({ otherEye })}
          />
          <Choices
            label='Lashes'
            options={LASHES}
            names={LASH_NAMES}
            value={look.lashes}
            onChange={(lashes) => setLook({ lashes })}
          />
          <Choices
            label='Brows'
            options={BROWS}
            names={BROW_NAMES}
            value={look.brows}
            onChange={(brows) => setLook({ brows })}
          />
        </>
      ),
    },
    {
      name: 'Face',
      content: (
        <>
          <Swatches
            label='Nose'
            options={NOSES}
            paints={NOSE_PAINTS}
            value={look.nose}
            onChange={(nose) => setLook({ nose })}
          />
          <Choices
            label='Mouth'
            options={MOUTHS}
            // A bunny has two of them, in the middle
            names={look.species === 'bunny' ? { ...MOUTH_NAMES, fang: 'Teeth' } : MOUTH_NAMES}
            value={look.mouth}
            onChange={(mouth) => setLook({ mouth })}
          />
          <Choices
            label='Cheeks'
            options={CHEEKS}
            names={CHEEK_NAMES}
            value={look.cheeks}
            onChange={(cheeks) => setLook({ cheeks })}
          />
          <Swatches
            label='Cheek color'
            options={BLUSHES}
            paints={BLUSH_PAINTS}
            value={look.blush}
            disabled={look.cheeks === 'none'}
            onChange={(blush) => setLook({ blush })}
          />
          <Choices
            label='Whiskers'
            options={WHISKERS}
            names={WHISKER_NAMES}
            value={look.whiskers}
            onChange={(whiskers) => setLook({ whiskers })}
          />
        </>
      ),
    },
    {
      name: 'Hat',
      content: (
        <>
          <Choices label='Wearing' options={HATS} names={HAT_NAMES} value={look.hat} onChange={setHat} />
          <Swatches
            label='Color'
            options={CLOTHS}
            paints={CLOTH_PAINTS}
            value={look.hatColor}
            disabled={look.hat === 'none'}
            onChange={(hatColor) => setLook({ hatColor })}
          />
          <Choices
            label='Print'
            options={CLOTH_PATTERNS}
            names={CLOTH_PATTERN_NAMES}
            value={look.hatPattern}
            disabled={!PRINTED_HATS.includes(look.hat)}
            onChange={(hatPattern) => setLook({ hatPattern })}
          />
          <Swatches
            label='Print color'
            options={CLOTHS}
            paints={CLOTH_PAINTS}
            value={look.hatMark}
            disabled={!hasMark(look.hat, look.hatPattern, PRINTED_HATS.includes(look.hat))}
            onChange={(hatMark) => setLook({ hatMark })}
          />
        </>
      ),
    },
    {
      name: 'Neck',
      content: (
        <>
          <Choices
            label='Wearing'
            options={NECKWEAR}
            names={NECK_NAMES}
            value={look.neck}
            onChange={(neck) => setLook({ neck })}
          />
          <Swatches
            label='Color'
            options={CLOTHS}
            paints={CLOTH_PAINTS}
            value={look.neckColor}
            disabled={look.neck === 'none'}
            onChange={(neckColor) => setLook({ neckColor })}
          />
          <Choices
            label='Print'
            options={CLOTH_PATTERNS}
            names={CLOTH_PATTERN_NAMES}
            value={look.neckPattern}
            disabled={look.neck === 'none'}
            onChange={(neckPattern) => setLook({ neckPattern })}
          />
          <Swatches
            label='Print color'
            options={CLOTHS}
            paints={CLOTH_PAINTS}
            value={look.neckMark}
            disabled={!hasMark(look.neck, look.neckPattern)}
            onChange={(neckMark) => setLook({ neckMark })}
          />
        </>
      ),
    },
    {
      name: 'Clothes',
      content: (
        <>
          <Choices label='Wearing' options={CLOTHES} names={CLOTHES_NAMES} value={look.clothes} onChange={setClothes} />
          <Swatches
            label='Color'
            options={CLOTHS}
            paints={CLOTH_PAINTS}
            value={look.clothesColor}
            disabled={look.clothes === 'none'}
            onChange={(clothesColor) => setLook({ clothesColor })}
          />
          <Choices
            label='Print'
            options={CLOTH_PATTERNS}
            names={CLOTH_PATTERN_NAMES}
            value={look.clothesPattern}
            disabled={look.clothes === 'none'}
            onChange={(clothesPattern) => setLook({ clothesPattern })}
          />
          <Swatches
            label='Print color'
            options={CLOTHS}
            paints={CLOTH_PAINTS}
            value={look.clothesMark}
            disabled={!hasMark(look.clothes, look.clothesPattern)}
            onChange={(clothesMark) => setLook({ clothesMark })}
          />
        </>
      ),
    },
    {
      name: FLOATIE,
      content: (
        <Swatches
          label='Color'
          options={CLOTHS}
          paints={CLOTH_PAINTS}
          value={look.floatie}
          onChange={(floatie) => setLook({ floatie })}
        />
      ),
    },
  ];

  return (
    <Tabs value={tab} onValueChange={setTab} className='min-h-0 gap-4'>
      <TabsList className='w-full shrink-0'>
        {tabs.map(({ name }) => (
          <TabsTrigger key={name} value={name} className='px-0.5 font-bold max-md:text-xs md:px-1'>
            {name}
          </TabsTrigger>
        ))}
      </TabsList>
      {/* All in one place, so the card is as high as the highest and never changes size. They scroll if that's too high. */}
      <div className='-m-1.5 grid min-h-0 grid-cols-1 grid-rows-[minmax(0,1fr)]'>
        {tabs.map(({ name, content }) => (
          <TabsContent
            key={name}
            value={name}
            forceMount
            className='col-start-1 row-start-1 flex scrollbar-thin [scrollbar-color:var(--input)_transparent] flex-col gap-4 overflow-y-auto p-1.5 data-[state=inactive]:invisible'
          >
            {content}
          </TabsContent>
        ))}
      </div>
    </Tabs>
  );
}
