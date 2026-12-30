const FORMAT = new Intl.DateTimeFormat('en-US', { dateStyle: 'long', timeZone: 'UTC' });

/** A day such as 2026-12-26, in words. */
export const DateOf = ({ day }: { day: string }) => (
  <time dateTime={day} className='text-base font-bold text-muted-foreground'>
    {FORMAT.format(new Date(day))}
  </time>
);
