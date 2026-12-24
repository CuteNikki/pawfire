import { cleanText, FURS, MAX_NAME_LENGTH } from '@campfire/shared';
import { Button } from '@/components/ui/button';
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from '@/components/ui/card';
import { Input } from '@/components/ui/input';
import { FUR_COLORS } from '@/game/furs';
import { setLook, useStore } from '@/store';

export function JoinCard({ onJoin }: { onJoin: () => void }) {
  const { name, fur, phase, error, unsupported } = useStore();
  const joining = phase === 'joining';
  const message = unsupported ? 'This browser has no WebGL, which the game needs. Is hardware acceleration on?' : error;

  return (
    <div className='pointer-events-none absolute inset-0 flex items-end justify-center overflow-y-auto p-4 md:items-center md:justify-start md:pl-[10vw]'>
      <Card className='pointer-events-auto w-full max-w-sm shadow-xl'>
        <CardHeader>
          <CardTitle>
            <h1 className='font-display text-3xl'>Campfire</h1>
          </CardTitle>
          <CardDescription>A small island to hang out on with friends.</CardDescription>
        </CardHeader>
        <CardContent>
          <form
            className='flex flex-col gap-5'
            onSubmit={(event) => {
              event.preventDefault();
              if (cleanText(name, MAX_NAME_LENGTH)) onJoin();
            }}
          >
            <div className='flex flex-col gap-2'>
              <label htmlFor='name' className='text-sm font-bold'>
                Name
              </label>
              <Input
                id='name'
                value={name}
                maxLength={MAX_NAME_LENGTH}
                placeholder='What should we call you?'
                autoComplete='off'
                spellCheck={false}
                onChange={(event) => setLook({ name: event.target.value })}
              />
            </div>
            <fieldset className='flex flex-col gap-2'>
              <legend className='mb-2 text-sm font-bold'>
                Fur: <span className='text-muted-foreground'>{FUR_COLORS[fur].name}</span>
              </legend>
              <div className='flex flex-wrap gap-2.5'>
                {FURS.map((option) => (
                  <label
                    key={option}
                    className='size-10 cursor-pointer rounded-full border-2 border-card ring-2 ring-input transition-shadow has-checked:ring-3 has-checked:ring-primary has-focus-visible:outline-3 has-focus-visible:outline-offset-3 has-focus-visible:outline-ring'
                    style={{ backgroundColor: FUR_COLORS[option].coat }}
                  >
                    <input
                      type='radio'
                      name='fur'
                      className='sr-only'
                      aria-label={FUR_COLORS[option].name}
                      checked={option === fur}
                      onChange={() => setLook({ fur: option })}
                    />
                  </label>
                ))}
              </div>
            </fieldset>
            <Button size='lg' disabled={joining || unsupported || !cleanText(name, MAX_NAME_LENGTH)}>
              {joining ? 'Joining...' : 'Join the camp'}
            </Button>
            {message && (
              <p role='alert' className='text-sm font-semibold text-destructive'>
                {message}
              </p>
            )}
            <p className='hidden text-sm text-muted-foreground pointer-coarse:block'>
              You need a keyboard to walk around for now.
            </p>
          </form>
        </CardContent>
      </Card>
    </div>
  );
}
