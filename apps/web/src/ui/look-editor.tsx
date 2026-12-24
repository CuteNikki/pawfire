import { useEffect, useState } from 'react';

import {
  CHEEKS,
  CLOTH_PATTERNS,
  CLOTHES,
  CLOTHS,
  COATS,
  EYES,
  HATS,
  NECKWEAR,
  NOSES,
  PATTERNS,
  type Clothes,
  type ClothPattern,
  type Hat,
  type Neckwear,
} from '@campfire/shared';
import { Tabs, TabsContent, TabsList, TabsTrigger } from '@/components/ui/tabs';
import {
  CHEEK_NAMES,
  CLOTH_PAINTS,
  CLOTH_PATTERN_NAMES,
  CLOTHES_NAMES,
  COAT_PAINTS,
  EYE_PAINTS,
  HAT_NAMES,
  MARKED,
  NECK_NAMES,
  NOSE_PAINTS,
  PATTERN_NAMES,
  PRINTED_HATS,
} from '@/game/looks';
import { setClothes, setHat, setLook, useStore } from '@/store';

import { Choices, Swatches } from './options';

const FLOATIE = 'Floatie';

/** Whether anything on it has the color of the print. */
const hasMark = (kind: Hat | Clothes | Neckwear, pattern: ClothPattern, printed = kind !== 'none') =>
  (printed && pattern !== 'plain') || (MARKED as readonly string[]).includes(kind);

export function LookEditor() {
  const look = useStore((state) => state.look);
  const session = useStore((state) => state.session);
  const [tab, setTab] = useState('Coat');

  // They only see it on their cat otherwise once they take one at the dock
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
      name: 'Face',
      content: (
        <>
          <Swatches
            label='Eyes'
            options={EYES}
            paints={EYE_PAINTS}
            value={look.eyes}
            onChange={(eyes) => setLook({ eyes })}
          />
          <Swatches
            label='Nose'
            options={NOSES}
            paints={NOSE_PAINTS}
            value={look.nose}
            onChange={(nose) => setLook({ nose })}
          />
          <Choices
            label='Cheeks'
            options={CHEEKS}
            names={CHEEK_NAMES}
            value={look.cheeks}
            onChange={(cheeks) => setLook({ cheeks })}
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
          <TabsTrigger key={name} value={name} className='px-1 font-bold max-md:text-xs'>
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
