import { useEffect, useState, type ReactNode } from 'react';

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
  GLASSES,
  HATS,
  LASHES,
  LIGHTS,
  MOUTHS,
  NECKWEAR,
  NOSES,
  olderLook,
  PATTERNS,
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
  GLASSES_NAMES,
  HAT_NAMES,
  LASH_NAMES,
  LIGHT_NAMES,
  MARKED,
  MOUTH_NAMES,
  NECK_NAMES,
  NOSE_PAINTS,
  PATTERN_NAMES,
  PRINTED_HATS,
  WHISKER_NAMES,
} from '@/game/looks';
import { setClothes, setEyes, setGlasses, setHat, setLook, setSpecies, useStore } from '@/store';

import { Animals } from './animals';
import { Choices, Swatches } from './options';

const OUTFIT = 'Outfit';
/** What it's made of, each with options of its own. */
const PIECES = ['hat', 'glasses', 'neck', 'clothes', 'floatie', 'light'] as const;
type Piece = (typeof PIECES)[number];
const PIECE_NAMES: Record<Piece, string> = {
  hat: 'Hat',
  glasses: 'Glasses',
  neck: 'Neck',
  clothes: 'Clothes',
  floatie: 'Floatie',
  light: 'Light',
};

/** Whether anything on it has the color of the print. */
const hasMark = (kind: Hat | Clothes | Neckwear, pattern: ClothPattern, printed = kind !== 'none') =>
  (printed && pattern !== 'plain') || (MARKED as readonly string[]).includes(kind);

export function LookEditor() {
  const look = useStore((state) => state.look);
  const session = useStore((state) => state.session);
  const [tab, setTab] = useState('Coat');
  const [piece, setPiece] = useState<Piece>('hat');
  const showsFloatie = tab === OUTFIT && piece === 'floatie';

  // They only see it on their character otherwise once they take one at the dock
  useEffect(() => {
    if (!showsFloatie) return;
    session?.tryFloatie(true);
    return () => session?.tryFloatie(false);
  }, [session, showsFloatie]);
  const showsLight = tab === OUTFIT && piece === 'light';
  useEffect(() => {
    if (!showsLight) return;
    session?.tryLight(true);
    return () => session?.tryLight(false);
  }, [session, showsLight]);

  const pieces: Record<Piece, ReactNode> = {
    hat: (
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
    glasses: (
      <>
        <Choices label='Wearing' options={GLASSES} names={GLASSES_NAMES} value={look.glasses} onChange={setGlasses} />
        <Swatches
          label='Color'
          options={CLOTHS}
          paints={CLOTH_PAINTS}
          value={look.glassesColor}
          disabled={look.glasses === 'none'}
          onChange={(glassesColor) => setLook({ glassesColor })}
        />
      </>
    ),
    neck: (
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
    clothes: (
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
    floatie: (
      <Swatches
        label='Color'
        options={CLOTHS}
        paints={CLOTH_PAINTS}
        value={look.floatie}
        onChange={(floatie) => setLook({ floatie })}
      />
    ),
    light: (
      <>
        <Choices
          label='Holding'
          options={LIGHTS}
          names={LIGHT_NAMES}
          value={look.light}
          onChange={(light) => setLook({ light })}
        />
        <Swatches
          label='Color'
          options={CLOTHS}
          paints={CLOTH_PAINTS}
          value={look.lightColor}
          onChange={(lightColor) => setLook({ lightColor })}
        />
      </>
    ),
  };

  const tabs = [
    {
      name: 'Coat',
      content: (
        <>
          <Animals label='Animal' value={look.species} onChange={setSpecies} />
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
            options={EYE_SHAPES.filter((eyeShape) => olderLook({ ...look, eyeShape }).eyeShape === eyeShape)}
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
            options={LASHES.filter((lashes) => olderLook({ ...look, lashes }).lashes === lashes)}
            names={LASH_NAMES}
            value={look.lashes}
            onChange={(lashes) => setLook({ lashes })}
          />
          <Choices
            label='Brows'
            options={BROWS.filter((brows) => olderLook({ ...look, brows }).brows === brows)}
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
            options={WHISKERS.filter((whiskers) => olderLook({ ...look, whiskers }).whiskers === whiskers)}
            names={WHISKER_NAMES}
            value={look.whiskers}
            onChange={(whiskers) => setLook({ whiskers })}
          />
        </>
      ),
    },
    {
      name: OUTFIT,
      content: (
        <>
          <Choices label='Piece' options={PIECES} names={PIECE_NAMES} value={piece} onChange={setPiece} />
          {pieces[piece]}
        </>
      ),
    },
  ];

  return (
    <Tabs value={tab} onValueChange={setTab} className='min-h-0 gap-4'>
      <TabsList className='w-full shrink-0'>
        {tabs.map(({ name }) => (
          <TabsTrigger key={name} value={name} className='font-bold'>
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
