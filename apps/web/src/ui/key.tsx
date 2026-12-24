/** A key on the keyboard. */
export function Key({ children }: { children: string }) {
  return <kbd className='rounded-md border border-input bg-muted px-2 py-0.5 font-sans font-bold'>{children}</kbd>;
}
