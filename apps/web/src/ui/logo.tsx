import { cn } from 'cn';

function Name({ src, className }: { src: string; className?: string | undefined }) {
  return (
    <img
      src={src}
      alt='Pawfire'
      width={1049}
      height={250}
      draggable={false}
      // Only the one that shows gets loaded
      loading='lazy'
      className={cn('w-auto', className)}
    />
  );
}

/** The name with its paw. Set its height, the width follows. */
export function Logo({
  onWorld = false,
  className,
}: {
  /** Not on a menu, which may be dark. */ onWorld?: boolean;
  className?: string;
}) {
  if (onWorld) return <Name src='/logo.svg' className={className} />;
  return (
    <>
      <Name src='/logo.svg' className={cn(className, 'dark:hidden')} />
      <Name src='/logo-dark.svg' className={cn(className, 'hidden dark:block')} />
    </>
  );
}
