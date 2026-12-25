'use client';

import { ThemeProvider as Provider } from 'next-themes';
import type { ComponentProps } from 'react';

export const ThemeProvider = (props: ComponentProps<typeof Provider>) => <Provider {...props} />;
