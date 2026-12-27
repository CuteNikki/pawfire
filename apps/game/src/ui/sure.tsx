import { cn } from 'cn';

import { Button } from '@/components/ui/button';

interface Props {
  question: string;
  /** What happens then, in a word. */
  action: string;
  /** Whether it takes nothing away, and is no reason to be alarmed. */
  isGood?: boolean;
  onYes: () => void;
  onNo: () => void;
}

/** Asks once more, in place of what was clicked. */
export function Sure({ question, action, isGood = false, onYes, onNo }: Props) {
  return (
    <div className='grid gap-2'>
      <p className='text-sm'>{question}</p>
      {/* Good things are said in more words, which don't fit into half of the narrowest phones */}
      <div className={cn('grid gap-2', isGood ? 'grid-cols-[1fr_auto] sm:grid-cols-2' : 'grid-cols-2')}>
        <Button type='button' variant='outline' size='sm' className='font-bold' onClick={onNo}>
          Cancel
        </Button>
        <Button
          type='button'
          variant={isGood ? 'default' : 'destructive'}
          size='sm'
          className='font-bold'
          onClick={onYes}
        >
          {action}
        </Button>
      </div>
    </div>
  );
}

/** What blocking someone means. */
export const blockQuestion = (name: string) =>
  `Block ${name}? They can't come to your camp, talk to you, pat or hug you, or ask to be friends then. They aren't told.`;
