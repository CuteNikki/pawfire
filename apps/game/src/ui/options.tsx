import { cn } from 'cn';
import { useId, type ReactNode } from 'react';

import { Switch } from '@/components/ui/switch';

interface Props<Option extends string> {
  /** What is being picked, such as "Eyes". */
  label: string;
  options: readonly Option[];
  value: Option;
  onChange: (option: Option) => void;
  disabled?: boolean;
}

export function OptionGroup({
  label,
  value,
  disabled,
  children,
}: {
  label: string;
  value: string;
  disabled?: boolean;
  children: ReactNode;
}) {
  return (
    <fieldset disabled={disabled} className='transition-opacity disabled:opacity-40'>
      <legend className='mb-1.5 text-sm font-bold'>
        {label}: <span className='text-muted-foreground'>{value}</span>
      </legend>
      {children}
    </fieldset>
  );
}

/** Colors to pick one from. */
export function Swatches<Option extends string>({
  paints,
  options,
  ...props
}: Props<Option> & { paints: Record<Option, { name: string; color: string }> }) {
  const { label, value, onChange, disabled } = props;
  // Of its own, as only one of all options with the same name can be picked
  const name = useId();
  return (
    <OptionGroup label={label} value={disabled ? '-' : paints[value].name} disabled={disabled}>
      <div className='grid grid-cols-10 gap-1.5'>
        {options.map((option) => (
          <label
            key={option}
            title={paints[option].name}
            className='relative aspect-square cursor-pointer rounded-full border-2 border-card ring-2 ring-input transition-shadow has-checked:ring-3 has-checked:ring-primary has-focus-visible:outline-3 has-focus-visible:outline-offset-3 has-focus-visible:outline-ring has-disabled:cursor-default'
            style={{ backgroundColor: paints[option].color }}
          >
            <input
              type='radio'
              name={name}
              className='sr-only'
              aria-label={paints[option].name}
              checked={option === value}
              onChange={() => onChange(option)}
            />
          </label>
        ))}
      </div>
    </OptionGroup>
  );
}

const CHOICE =
  'relative flex h-8 cursor-pointer items-center justify-center rounded-md border border-input text-sm font-semibold transition-colors hover:bg-accent has-checked:border-primary has-checked:bg-primary has-checked:text-primary-foreground has-focus-visible:outline-3 has-focus-visible:outline-offset-2 has-focus-visible:outline-ring';

/** Words to pick one from. */
export function Choices<Option extends string>({
  names,
  options,
  short = false,
  note,
  ...props
}: Props<Option> & {
  names: Record<Option, string>;
  /** For four words in a row. */
  short?: boolean;
  /** More about the value. */
  note?: string | undefined;
}) {
  const { label, value, onChange, disabled } = props;
  // Of its own, as only one of all options with the same name can be picked
  const name = useId();
  return (
    <OptionGroup label={label} value={note ? `${names[value]}, ${note}` : names[value]} disabled={disabled}>
      <div className={cn('grid gap-2', short ? 'grid-cols-4' : options.length === 2 ? 'grid-cols-2' : 'grid-cols-3')}>
        {options.map((option) => (
          <label key={option} className={cn(CHOICE, short && 'max-sm:text-xs')}>
            <input
              type='radio'
              name={name}
              className='sr-only'
              checked={option === value}
              onChange={() => onChange(option)}
            />
            {names[option]}
          </label>
        ))}
      </div>
    </OptionGroup>
  );
}

/** Words to pick a few from. */
export function Picks<Option extends string>({
  label,
  names,
  options,
  most,
  picked,
  onChange,
}: {
  label: string;
  names: Record<Option, string>;
  options: readonly Option[];
  most: number;
  picked: readonly Option[];
  onChange: (picked: Option[]) => void;
}) {
  return (
    <OptionGroup label={label} value={`${picked.length} / ${most}`}>
      <div className='grid grid-cols-3 gap-2'>
        {options.map((option) => {
          const isPicked = picked.includes(option);
          return (
            <label
              key={option}
              className={cn(
                CHOICE,
                'transition-opacity has-disabled:cursor-default has-disabled:opacity-50 max-sm:text-xs',
              )}
            >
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
    </OptionGroup>
  );
}

/** On or off. */
export function Toggle({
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
    <div className='grid content-start gap-1'>
      {/* The switch is right after its label, as nobody finds it at the other end of a wide row */}
      <div className='flex items-center gap-2.5'>
        <label htmlFor={id} className={cn('text-sm font-bold wrap-anywhere', !disabled && 'cursor-pointer')}>
          {label}
        </label>
        <Switch
          id={id}
          aria-describedby={children ? about : undefined}
          checked={value}
          disabled={disabled}
          onCheckedChange={onChange}
        />
      </div>
      {children && (
        <p id={about} className='text-sm text-muted-foreground'>
          {children}
        </p>
      )}
    </div>
  );
}

/** Several to turn on and off, closer together than what else there is. */
export const TOGGLES = 'grid content-start gap-y-2.5';
