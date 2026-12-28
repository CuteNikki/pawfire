import { cn } from 'cn';
import { useId, type ReactNode } from 'react';

import { isOwnColor, type OwnColor } from '@campfire/shared';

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
}: Omit<Props<Option>, 'value'> & {
  paints: Record<Option, { name: string; color: string }>;
  /** Any other color comes from a newer game, which has more to pick from. */
  value: Option | OwnColor;
}) {
  const { label, value, onChange, disabled } = props;
  // Of its own, as only one of all options with the same name can be picked
  const name = useId();
  return (
    <OptionGroup
      label={label}
      value={disabled ? '-' : isOwnColor(value) ? 'Own color' : paints[value as Option].name}
      disabled={disabled}
    >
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
  ...props
}: Props<Option> & {
  names: Record<Option, string>;
  /** For four words in a row. */
  short?: boolean;
}) {
  const { label, value, onChange, disabled } = props;
  // Of its own, as only one of all options with the same name can be picked
  const name = useId();
  return (
    <OptionGroup label={label} value={names[value]} disabled={disabled}>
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
