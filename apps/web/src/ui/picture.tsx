import { useEffect, useState } from 'react';

import type { Look } from '@campfire/shared';
import { useStore } from '@/store';

/** The pictures taken so far, by what's on them. */
const pictures = new Map<string, string>();

/** A character, as soon as there is a picture of it. */
export function Picture({ look }: { look: Look }) {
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
