import { useEffect, useRef } from 'react';

import { Session } from '@/session';
import { useStore } from '@/store';

import { Hud } from './hud';
import { JoinCard } from './join-card';

export function App() {
  const container = useRef<HTMLDivElement>(null);
  const session = useStore((state) => state.session);
  const phase = useStore((state) => state.phase);

  useEffect(() => {
    if (!container.current) return;
    let created: Session;
    try {
      created = new Session(container.current);
    } catch (error) {
      console.error(error);
      useStore.setState({ unsupported: true });
      return;
    }
    useStore.setState({ session: created });
    return () => {
      created.dispose();
      useStore.setState({ session: null });
    };
  }, []);

  const inMenu = phase === 'menu' || phase === 'joining';

  return (
    <main className='relative h-dvh overflow-hidden'>
      <div ref={container} className='absolute inset-0' />
      {inMenu ? <JoinCard onJoin={() => session?.join()} /> : session && <Hud session={session} />}
    </main>
  );
}
