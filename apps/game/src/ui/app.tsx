import { useEffect, useRef } from 'react';

import { watchDevice, watchLayout } from '@/device';
import { endLoading } from '@/loading';
import { Session } from '@/session';
import { isInMenu, useStore } from '@/store';

import { Home } from './home';
import { Hud } from './hud';
import { RecordingDialog } from './recording';
import { usePad } from './use-pad';

export function App() {
  const container = useRef<HTMLDivElement>(null);
  const session = useStore((state) => state.session);
  const inMenu = useStore(isInMenu);

  useEffect(() => {
    if (!container.current) return;
    let created: Session;
    try {
      created = new Session(container.current);
    } catch (error) {
      console.error(error);
      useStore.setState({ unsupported: true });
      endLoading();
      return;
    }
    useStore.setState({ session: created });
    void created.ready.finally(() => {
      if (useStore.getState().session === created) endLoading();
    });
    return () => {
      created.dispose();
      useStore.setState({ session: null });
    };
  }, []);

  usePad();
  useEffect(() => {
    const listeners = new AbortController();
    watchDevice(listeners.signal);
    watchLayout(listeners.signal);
    return () => listeners.abort();
  }, []);

  const camp = useStore((state) => state.camp?.about.code);

  return (
    <main className='relative h-dvh touch-manipulation overflow-hidden select-none'>
      <div ref={container} className='absolute inset-0' />
      {/* Another camp starts with nothing open */}
      {inMenu ? <Home session={session} /> : session && <Hud key={camp} session={session} />}
      <RecordingDialog />
    </main>
  );
}
