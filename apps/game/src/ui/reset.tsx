import { useState } from 'react';

import { Button } from '@/components/ui/button';
import { isUsual, pageOf, type Page } from '@/settings';
import { setSettings, useStore, USUAL_SETTINGS } from '@/store';

import { ButtonRow, Rows } from './rows';

/** Sets a whole page back. That can be undone until something on it changes. */
export function Reset<Values>({
  page,
  values,
  isUsual,
  onReset,
  onUndo,
}: {
  page: string;
  /** What's on it now. */
  values: Values;
  isUsual: boolean;
  onReset: () => void;
  onUndo: (values: Values) => void;
}) {
  const [before, setBefore] = useState<Values | null>(null);
  const canUndo = isUsual && before !== null;
  return (
    <Rows>
      <ButtonRow
        label={`Reset ${page}`}
        button={
          <Button
            variant='outline'
            size='sm'
            className='w-18 shrink-0 font-bold'
            disabled={isUsual && !canUndo}
            onClick={() => {
              setBefore(canUndo ? null : values);
              if (canUndo) onUndo(before);
              else onReset();
            }}
          >
            {canUndo ? 'Undo' : 'Reset'}
          </Button>
        }
      >
        Sets everything on this page back to how it was at first.
      </ButtonRow>
    </Rows>
  );
}

/** For a page of what's kept on this device. */
export function ResetPage({ page, name }: { page: Page; name: string }) {
  const settings = useStore((state) => state.settings);
  return (
    <Reset
      page={name}
      values={pageOf(page, settings)}
      isUsual={isUsual(page, settings, USUAL_SETTINGS)}
      onReset={() => setSettings(pageOf(page, USUAL_SETTINGS))}
      onUndo={setSettings}
    />
  );
}
