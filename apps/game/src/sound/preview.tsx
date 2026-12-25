import { Play, Square } from 'lucide-react';
import { StrictMode, useEffect, useState } from 'react';
import { createRoot } from 'react-dom/client';

import '../index.css';

import { Button } from '@/components/ui/button';

import { startTheme } from '../theme';
import { filesOf, recipeOf, SOUND_GROUPS, SOUND_NAMES, type SoundGroup, type SoundName } from './recipes';
import { sounds } from './sounds';

const TITLES: Record<SoundGroup, string> = {
  menus: 'Menus',
  messages: 'Messages',
  world: 'Steps and actions',
  nature: 'Nature',
};

/** `rainOnTent` as `Rain on tent`. */
const inWords = (name: SoundName) =>
  name
    .replace(/^./, (first) => first.toUpperCase())
    .replace(/[A-Z]/g, (one, at) => (at ? ` ${one.toLowerCase()}` : one));

function OneSound({ name }: { name: SoundName }) {
  const { loops, variants = 1 } = recipeOf(name);
  const count = filesOf(name)?.length ?? variants;
  const [isOn, setOn] = useState(false);
  useEffect(() => {
    if (!isOn) return;
    const loop = sounds.loop(name);
    // It may still be waking up the first time
    const timer = setInterval(() => loop.set(1), 100);
    return () => {
      clearInterval(timer);
      loop.stop();
    };
  }, [isOn, name]);
  const Icon = isOn ? Square : Play;
  return (
    <Button
      variant='outline'
      className='justify-start'
      aria-pressed={loops && isOn}
      onClick={() => (loops ? setOn(!isOn) : sounds.play(name))}
    >
      <Icon />
      {inWords(name)}
      {count > 1 && (
        <span className='ml-auto text-xs text-muted-foreground' title={`${count} different ones, in turn`}>
          {count}
        </span>
      )}
    </Button>
  );
}

/** Every sound by itself, as loud as in the game with the player's settings. */
function Preview() {
  return (
    <main className='h-svh overflow-y-auto bg-background'>
      <div className='mx-auto grid max-w-4xl gap-8 p-6'>
        <header className='grid gap-1'>
          <h1 className='text-xl font-bold'>Sounds</h1>
          <p className='text-sm text-muted-foreground'>
            As loud as in the game, with its audio settings. A number says how many different ones there are, so press
            it again to hear another one. Those that go on play until they are pressed again.
          </p>
        </header>
        {SOUND_GROUPS.map((group) => (
          <section key={group} className='grid gap-3'>
            <h2 className='text-sm font-bold'>{TITLES[group]}</h2>
            <div className='grid grid-cols-[repeat(auto-fill,minmax(10rem,1fr))] gap-2'>
              {SOUND_NAMES.filter((name) => recipeOf(name).group === group).map((name) => (
                <OneSound key={name} name={name} />
              ))}
            </div>
          </section>
        ))}
      </div>
    </main>
  );
}

const root = document.getElementById('root');
if (!root) throw new Error('The page has no #root');
startTheme();
// They take a moment to make
void sounds.context;
createRoot(root).render(
  <StrictMode>
    <Preview />
  </StrictMode>,
);
