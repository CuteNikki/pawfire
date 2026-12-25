import { cn } from 'cn';
import { Slider as SliderPrimitive } from 'radix-ui';
import * as React from 'react';

import { sounds } from '@/sound/sounds';

/** One value to drag. Its name and the text for its value belong to what gets the focus. */
function Slider({
  className,
  'aria-label': label,
  'aria-valuetext': text,
  onValueChange,
  ...props
}: React.ComponentProps<typeof SliderPrimitive.Root>) {
  return (
    <SliderPrimitive.Root
      data-slot='slider'
      className={cn(
        'relative flex h-6 w-full cursor-pointer touch-none items-center select-none data-disabled:cursor-default data-disabled:opacity-50',
        className,
      )}
      onValueChange={(values) => {
        onValueChange?.(values);
        sounds.play('tick');
      }}
      {...props}
    >
      <SliderPrimitive.Track
        data-slot='slider-track'
        className='relative h-2 w-full grow overflow-hidden rounded-full bg-input'
      >
        <SliderPrimitive.Range data-slot='slider-range' className='absolute h-full bg-primary' />
      </SliderPrimitive.Track>
      <SliderPrimitive.Thumb
        data-slot='slider-thumb'
        aria-label={label}
        aria-valuetext={text}
        className='block size-5 rounded-full border-2 border-primary bg-background shadow-sm ring-ring/50 transition-shadow outline-none hover:ring-3 focus-visible:ring-3'
      />
    </SliderPrimitive.Root>
  );
}

export { Slider };
