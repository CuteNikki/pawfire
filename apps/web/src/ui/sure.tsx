import { Button } from '@/components/ui/button';

interface Props {
  question: string;
  /** What happens then, in a word. */
  action: string;
  onYes: () => void;
  onNo: () => void;
}

/** Asks once more, in place of what was clicked. */
export function Sure({ question, action, onYes, onNo }: Props) {
  return (
    <div className='grid gap-2'>
      <p className='text-sm'>{question}</p>
      <div className='grid grid-cols-2 gap-2'>
        <Button type='button' variant='outline' size='sm' className='font-bold' onClick={onNo}>
          Cancel
        </Button>
        <Button type='button' variant='destructive' size='sm' className='font-bold' onClick={onYes}>
          {action}
        </Button>
      </div>
    </div>
  );
}

/** What blocking someone means. */
export const blockQuestion = (name: string) =>
  `Block ${name}? They can't come to your camp, talk to you, pat or hug you, or ask to be friends then. They aren't told.`;
