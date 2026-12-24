import { CHEEKS, CLOTH_PATTERNS, CLOTHS, COATS, EYES, NECKWEAR, NOSES, PATTERNS } from '@campfire/shared';
import { Tabs, TabsContent, TabsList, TabsTrigger } from '@/components/ui/tabs';
import {
  CHEEK_NAMES,
  CLOTH_PAINTS,
  CLOTH_PATTERN_NAMES,
  COAT_PAINTS,
  EYE_PAINTS,
  NECK_NAMES,
  NOSE_PAINTS,
  PATTERN_NAMES,
} from '@/game/looks';
import { setLook, useStore } from '@/store';

import { Choices, Swatches } from './options';

export function LookEditor() {
  const look = useStore((state) => state.look);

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
            label='Fabric'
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
        </>
      ),
    },
  ];

  return (
    <Tabs defaultValue='Coat' className='gap-4'>
      <TabsList className='w-full'>
        {tabs.map(({ name }) => (
          <TabsTrigger key={name} value={name} className='font-bold'>
            {name}
          </TabsTrigger>
        ))}
      </TabsList>
      {/* All in one place, so the card is as high as the highest and never changes size */}
      <div className='grid grid-cols-1'>
        {tabs.map(({ name, content }) => (
          <TabsContent
            key={name}
            value={name}
            forceMount
            className='col-start-1 row-start-1 flex flex-col gap-4 data-[state=inactive]:invisible'
          >
            {content}
          </TabsContent>
        ))}
      </div>
    </Tabs>
  );
}
