import { cn } from 'cn';
import { useId, type ReactNode } from 'react';

import { Slider } from '@/components/ui/slider';
import { Switch } from '@/components/ui/switch';

/** The room around what's in a row. */
export const ROW = 'px-3 py-2.5 @2xs:px-4';
/** What there is to pick or drag is as wide in every row, and below its name where there's no room next to it. */
const WIDE_ROW = cn(ROW, 'grid grid-cols-1 items-center gap-x-6 gap-y-2 @lg:min-h-14 @lg:grid-cols-[1fr_20rem]');

/** Settings that belong together, one below the other. */
export function Rows({
  title,
  about,
  button,
  list = false,
  children,
}: {
  title?: string;
  /** What to know about all of them. */
  about?: ReactNode;
  button?: ReactNode;
  /** For a list of players or parties. */
  list?: boolean;
  children: ReactNode;
}) {
  const id = useId();
  const Box = list ? 'ul' : 'div';
  return (
    <section aria-labelledby={title && id} className='grid grid-cols-1 gap-2 @lg:col-span-full'>
      {title && (
        <div className='flex min-h-6 items-center justify-between gap-4'>
          <h3 id={id} className='font-bold'>
            {title}
          </h3>
          {button}
        </div>
      )}
      {about}
      <Box className='grid grid-cols-1 divide-y rounded-xl border'>{children}</Box>
    </section>
  );
}

/** Something short at the end of a row, next to its name. */
export function Row({ label, children }: { label: string; children: ReactNode }) {
  return (
    <div className={cn(ROW, 'flex min-h-12 items-center justify-between gap-4 py-1.5 text-sm')}>
      <span className='font-bold'>{label}</span>
      {children}
    </div>
  );
}

/** Something to do, with a button for it at the end. */
export function ButtonRow({ label, button, children }: { label: string; button: ReactNode; children: ReactNode }) {
  return (
    <div className={cn(ROW, 'flex items-start justify-between gap-4 text-sm')}>
      <div className='grid gap-0.5 py-1'>
        <span className='font-bold'>{label}</span>
        <p className='text-muted-foreground'>{children}</p>
      </div>
      {button}
    </div>
  );
}

/** On or off. All of the row turns it. */
export function SwitchRow({
  label,
  value,
  disabled,
  onChange,
  children,
}: {
  label: string;
  value: boolean;
  disabled?: boolean;
  onChange: (value: boolean) => void;
  /** What to know about it. */
  children?: ReactNode;
}) {
  const id = useId();
  const about = `${id}-about`;
  return (
    <label
      className={cn(
        ROW,
        // The switch is next to the name and as far from the line above, however much there is to say about it
        'flex items-start justify-between gap-4 py-3.5 text-sm transition-opacity',
        disabled ? 'opacity-40' : 'cursor-pointer',
      )}
    >
      <span className='grid gap-0.5'>
        <span id={id} className='font-bold wrap-anywhere'>
          {label}
        </span>
        {children && (
          <span id={about} className='text-muted-foreground'>
            {children}
          </span>
        )}
      </span>
      <Switch
        aria-labelledby={id}
        aria-describedby={children ? about : undefined}
        checked={value}
        disabled={disabled}
        // The row is see-through already
        className='my-px disabled:opacity-100'
        onCheckedChange={onChange}
      />
    </label>
  );
}

/** By how many there are to pick from. */
const COLUMNS: Record<number, string> = {
  2: 'grid-cols-2',
  4: 'grid-cols-4',
  7: 'grid-cols-3 @lg:grid-cols-4',
  8: 'grid-cols-3 @2xs:grid-cols-4',
};

/** What a row is called, and what to know about it. */
function Name({
  id,
  htmlFor,
  label,
  about,
}: {
  id?: string;
  htmlFor?: string | undefined;
  label: string;
  about?: string | undefined;
}) {
  const Label = htmlFor ? 'label' : 'span';
  return (
    // As far from the line above as in rows with a switch
    <div className='grid gap-0.5 pt-1 @lg:pb-1'>
      <Label id={id} htmlFor={htmlFor} className='font-bold'>
        {label}
      </Label>
      {about && <p className='text-muted-foreground'>{about}</p>}
    </div>
  );
}

/** Anything else to pick from or to do, as wide as in the rows around it. */
export function WideRow({
  label,
  htmlFor,
  about,
  disabled,
  children,
}: {
  label: string;
  /** The id of the field that it names. */
  htmlFor?: string;
  about?: string;
  disabled?: boolean;
  children: ReactNode;
}) {
  return (
    <div className={cn(WIDE_ROW, 'text-sm transition-opacity', disabled && 'opacity-40')}>
      <Name htmlFor={htmlFor} label={label} about={about} />
      {children}
    </div>
  );
}

/** Around everything there is to pick from. */
const track = (options: readonly unknown[]) =>
  cn('grid gap-1 rounded-lg bg-muted p-1', COLUMNS[options.length] ?? 'grid-cols-3');
const OPTION =
  'relative flex h-7 cursor-pointer items-center justify-center rounded-md text-xs font-semibold transition hover:bg-accent has-checked:bg-primary has-checked:text-primary-foreground has-focus-visible:outline-3 has-focus-visible:outline-ring has-disabled:pointer-events-none @2xs:text-sm';

/** Words to pick one from. */
export function PickRow<Option extends string>({
  label,
  about,
  names,
  options,
  value,
  disabled,
  onChange,
}: {
  label: string;
  /** What to know about it. */
  about?: string;
  names: Record<Option, string>;
  options: readonly Option[];
  value: Option;
  disabled?: boolean;
  onChange: (option: Option) => void;
}) {
  // Of its own, as only one of all options with the same name can be picked
  const id = useId();
  return (
    <div
      role='radiogroup'
      aria-labelledby={id}
      className={cn(WIDE_ROW, 'text-sm transition-opacity', disabled && 'opacity-40')}
    >
      <Name id={id} label={label} about={about} />
      <div className={track(options)}>
        {options.map((option) => (
          <label key={option} className={OPTION}>
            <input
              type='radio'
              name={id}
              className='sr-only'
              checked={option === value}
              disabled={disabled}
              onChange={() => onChange(option)}
            />
            {names[option]}
          </label>
        ))}
      </div>
    </div>
  );
}

/** Words to pick a few from. */
export function PicksRow<Option extends string>({
  label,
  about,
  names,
  options,
  most,
  picked,
  onChange,
}: {
  label: string;
  /** What to know about it. */
  about?: string;
  names: Record<Option, string>;
  options: readonly Option[];
  most: number;
  picked: readonly Option[];
  onChange: (picked: Option[]) => void;
}) {
  const id = useId();
  return (
    <fieldset aria-labelledby={id} className={cn(WIDE_ROW, 'text-sm')}>
      <Name id={id} label={label} about={about} />
      <div className={track(options)}>
        {options.map((option) => {
          const isPicked = picked.includes(option);
          return (
            <label key={option} className={cn(OPTION, 'has-disabled:opacity-50')}>
              <input
                type='checkbox'
                className='sr-only'
                checked={isPicked}
                disabled={!isPicked && picked.length >= most}
                onChange={() => onChange(isPicked ? picked.filter((one) => one !== option) : [...picked, option])}
              />
              {names[option]}
            </label>
          );
        })}
      </div>
    </fieldset>
  );
}

/** A value to drag. */
export function SliderRow({
  label,
  value,
  text,
  disabled,
  onChange,
  onCommit,
  about,
  children,
  ...range
}: {
  label: string;
  value: number;
  /** The value, as players read it. */
  text: string;
  disabled?: boolean;
  min?: number;
  max: number;
  step?: number;
  onChange: (value: number) => void;
  /** Once they let go of it. */
  onCommit?: (value: number) => void;
  /** What to know about it. */
  about?: string;
  /** What else belongs to it, below. */
  children?: ReactNode;
}) {
  return (
    <div className={cn(WIDE_ROW, 'text-sm transition-opacity', disabled && 'opacity-40')}>
      <Name label={label} about={about} />
      <div className='flex items-center gap-3'>
        <Slider
          {...range}
          aria-label={label}
          aria-valuetext={text}
          disabled={disabled}
          className='data-disabled:opacity-100'
          value={[value]}
          onValueChange={([picked = value]) => onChange(picked)}
          onValueCommit={([picked = value]) => onCommit?.(picked)}
        />
        <span className='w-10 shrink-0 text-right text-muted-foreground tabular-nums'>{text}</span>
      </div>
      {children}
    </div>
  );
}
