import type { Metadata, Viewport } from 'next';
import { Fredoka, Nunito } from 'next/font/google';
import type { ReactNode } from 'react';

import { Footer } from '@/components/site/frame/footer';
import { Navbar } from '@/components/site/frame/navbar';
import { ThemeProvider } from '@/components/theme/provider';
import { SITE_DESCRIPTION, SITE_NAME, SITE_URL } from '@/lib/site';

import './globals.css';

const fredoka = Fredoka({ variable: '--font-fredoka', subsets: ['latin'] });
const nunito = Nunito({ variable: '--font-nunito', subsets: ['latin'] });

export const metadata: Metadata = {
  metadataBase: new URL(SITE_URL),
  title: { default: `${SITE_NAME}: a cozy campfire game`, template: `%s | ${SITE_NAME}` },
  description: SITE_DESCRIPTION,
  applicationName: SITE_NAME,
  openGraph: { type: 'website', siteName: SITE_NAME, locale: 'en_US' },
  twitter: { card: 'summary_large_image' },
};

export const viewport: Viewport = {
  viewportFit: 'cover',
  themeColor: [
    { media: '(prefers-color-scheme: light)', color: '#fffaf3' },
    { media: '(prefers-color-scheme: dark)', color: '#211826' },
  ],
};

export default function RootLayout({ children }: { children: ReactNode }) {
  return (
    <html
      lang='en'
      className={`${fredoka.variable} ${nunito.variable} antialiased motion-safe:scroll-smooth`}
      data-scroll-behavior='smooth'
      suppressHydrationWarning
    >
      <body className='flex min-h-svh flex-col'>
        <ThemeProvider attribute='class' defaultTheme='system' enableSystem disableTransitionOnChange>
          <a
            href='#content'
            className='fixed top-2 left-2 z-20 translate-y-[-200%] rounded-lg bg-foreground px-4 py-2.5 text-background focus:translate-y-0 print:hidden'
          >
            Skip to the content
          </a>
          <Navbar />
          <main id='content' className='flex-1 outline-none' tabIndex={-1}>
            {children}
          </main>
          <Footer />
        </ThemeProvider>
      </body>
    </html>
  );
}
