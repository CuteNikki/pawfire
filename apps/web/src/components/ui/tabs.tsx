'use client';

import { cn } from 'cn';
import { Tabs as Primitive } from 'radix-ui';
import type { ComponentProps } from 'react';

export const Tabs = Primitive.Root;

export const TabsList = ({ className, ...props }: ComponentProps<typeof Primitive.List>) => (
  <Primitive.List
    data-slot='tabs-list'
    className={cn('flex w-fit max-w-full gap-1 rounded-full bg-accent p-1', className)}
    {...props}
  />
);

export const TabsTrigger = ({ className, ...props }: ComponentProps<typeof Primitive.Trigger>) => (
  <Primitive.Trigger
    data-slot='tabs-trigger'
    className={cn(
      "inline-flex cursor-pointer items-center gap-2 rounded-full px-4 py-2 leading-snug font-bold text-muted-foreground transition-colors duration-200 hover:text-foreground data-[state=active]:bg-card data-[state=active]:text-foreground data-[state=active]:shadow-sm [&_svg:not([class*='size-'])]:size-4.5",
      className,
    )}
    {...props}
  />
);

export const TabsContent = ({ className, ...props }: ComponentProps<typeof Primitive.Content>) => (
  <Primitive.Content data-slot='tabs-content' className={cn('outline-none', className)} {...props} />
);
