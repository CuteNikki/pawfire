import { rems } from '@/lib/pictures';

import { Moving, type Who } from './moving';

const FRIENDS: Who[] = [
  { animal: 'cat', outfit: 7 },
  { animal: 'redPanda', outfit: 10 },
  { animal: 'raccoon', outfit: 10 },
];

/** Three in the meadow, dressed up. */
export const Trio = () => (
  <div className='relative flex aspect-16/10 items-end justify-center overflow-hidden rounded-xl bg-linear-to-b from-sky-from to-sky-to to-75% pb-[4%]'>
    <svg viewBox='0 0 800 500' preserveAspectRatio='none' aria-hidden className='absolute inset-0 size-full'>
      <path fill='var(--meadow-far)' d='M0 330c160-50 330-40 460-6s250 20 340-14v190H0Z' />
      <path fill='var(--meadow-near)' d='M0 392c200-36 400-30 560-8s170 8 240-2v118H0Z' />
    </svg>
    {FRIENDS.map((friend) => (
      <div key={friend.animal} className='relative mx-[-2%] w-[36%]'>
        <Moving {...friend} sizes={`(min-width: 64rem) ${rems(16)}, 36vw`} />
      </div>
    ))}
  </div>
);
