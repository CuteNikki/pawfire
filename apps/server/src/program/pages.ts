import { fileURLToPath } from 'node:url';

import type { Routes } from '../http';
import { DEVICES, type SignIn } from './sign-ins';

/** Where players say yes to signing in with the program. It's short, as they have to type it on another device. */
export const LINK = '/link';

/** Only the page that shows the code and asks whether it's the same has this in its form. */
export const COMPARED = 'compared';

/** What someone has to have in their browser for these pages, all from here but the picture at Discord. No scripts at all. */
const POLICY = [
  "default-src 'none'",
  "style-src 'self'",
  "font-src 'self'",
  "img-src 'self' https://cdn.discordapp.com",
  // Where the program listens is where a form of `continueHere` leads to
  "form-action 'self' http://127.0.0.1:*",
  "base-uri 'none'",
  // Another website could put it below something else to click on
  "frame-ancestors 'none'",
].join('; ');
const HEADERS = {
  'Content-Type': 'text/html; charset=utf-8',
  'Content-Security-Policy': POLICY,
  'Cache-Control': 'no-store',
  'X-Content-Type-Options': 'nosniff',
  // Forms still have to say where they come from
  'Referrer-Policy': 'same-origin',
  'X-Robots-Tag': 'noindex',
};

/** Text that is HTML already. */
class Html {
  constructor(readonly text: string) {}
}
type Part = string | Html | false | null;
const put = (part: Part) => (part instanceof Html ? part.text : part ? Bun.escapeHTML(part) : '');
/** Nothing that's put in can be anything but words. */
const html = (texts: TemplateStringsArray, ...parts: Part[]) =>
  new Html(texts.reduce((whole, text, i) => whole + put(parts[i - 1] ?? null) + text));

const DISCORD = html`<svg viewBox="0 0 24 24" fill="currentColor" aria-hidden="true">
  <path
    d="M20.317 4.3698a19.7913 19.7913 0 00-4.8851-1.5152.0741.0741 0 00-.0785.0371c-.211.3753-.4447.8648-.6083 1.2495-1.8447-.2762-3.68-.2762-5.4868 0-.1636-.3933-.4058-.8742-.6177-1.2495a.077.077 0 00-.0785-.037 19.7363 19.7363 0 00-4.8852 1.515.0699.0699 0 00-.0321.0277C.5334 9.0458-.319 13.5799.0992 18.0578a.0824.0824 0 00.0312.0561c2.0528 1.5076 4.0413 2.4228 5.9929 3.0294a.0777.0777 0 00.0842-.0276c.4616-.6304.8731-1.2952 1.226-1.9942a.076.076 0 00-.0416-.1057c-.6528-.2476-1.2743-.5495-1.8722-.8923a.077.077 0 01-.0076-.1277c.1258-.0943.2517-.1923.3718-.2914a.0743.0743 0 01.0776-.0105c3.9278 1.7933 8.18 1.7933 12.0614 0a.0739.0739 0 01.0785.0095c.1202.099.246.1981.3728.2924a.077.077 0 01-.0066.1276 12.2986 12.2986 0 01-1.873.8914.0766.0766 0 00-.0407.1067c.3604.698.7719 1.3628 1.225 1.9932a.076.076 0 00.0842.0286c1.961-.6067 3.9495-1.5219 6.0023-3.0294a.077.077 0 00.0313-.0552c.5004-5.177-.8382-9.6739-3.5485-13.6604a.061.061 0 00-.0312-.0286zM8.02 15.3312c-1.1825 0-2.1569-1.0857-2.1569-2.419 0-1.3332.9555-2.4189 2.157-2.4189 1.2108 0 2.1757 1.0952 2.1568 2.419 0 1.3332-.9555 2.4189-2.1569 2.4189zm7.9748 0c-1.1825 0-2.1569-1.0857-2.1569-2.419 0-1.3332.9554-2.4189 2.1569-2.4189 1.2108 0 2.1757 1.0952 2.1568 2.419 0 1.3332-.946 2.4189-2.1568 2.4189Z"
  />
</svg>`;

const PROBLEMS = {
  unknown: 'No game waits with that code. Codes only work once, and for ten minutes.',
  often: 'Those were too many wrong codes. Please try again in a minute.',
} as const;

function whole(title: string, content: Html, status = 200) {
  const { text } = html`<!doctype html>
    <html lang="en">
      <head>
        <meta charset="utf-8" />
        <meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover" />
        <meta name="color-scheme" content="light dark" />
        <title>${title} | Pawfire</title>
        <link rel="icon" type="image/svg+xml" href="/favicon.svg" />
        <link rel="stylesheet" href="${LINK}/style.css" />
      </head>
      <body>
        <main>
          <img class="logo" src="${LINK}/logo.svg" alt="Pawfire" width="166" height="44" />
          <h1>${title}</h1>
          ${content}
        </main>
      </body>
    </html>`;
  return new Response(text, { status, headers: HEADERS });
}

interface SignedIn {
  id: string;
  person: { name: string; picture: string } | null;
}
const personOf = ({ person }: SignedIn) =>
  html`<div class="person">
    ${person && html`<img src="${person.picture}" alt="" width="44" height="44" referrerpolicy="no-referrer" />`}
    <p>
      <strong>${person?.name ?? 'Your account'}</strong>
      <a href="/api/auth/discord/program?other">Use another account</a>
    </p>
  </div>`;
const codeOf = ({ code }: SignIn) => html`<p class="code">${code}</p>`;

/** The pages for signing in with the program. `website` has the terms and the privacy policy. */
export function pages({ website }: { website: string | null }) {
  const terms =
    website !== null &&
    html`<p class="muted">
      By signing in, you agree to our <a href="${website}/terms">terms</a> and
      <a href="${website}/privacy">privacy policy</a>. Voice chat is recorded for reports.
    </p>`;

  return {
    typeCode: (problem?: keyof typeof PROBLEMS) =>
      whole(
        'Sign in to the game',
        html`<form method="post" action="${LINK}/code">
            <label for="code">Type the code that the game on your computer or console shows:</label>
            <input
              id="code"
              name="code"
              class="code"
              required
              maxlength="12"
              placeholder="XXXX-XXXX"
              autocomplete="off"
              autocapitalize="characters"
              autocorrect="off"
              spellcheck="false"
              ${problem ? html`aria-invalid="true" aria-describedby="problem"` : null}
            />
            ${problem ? html`<p id="problem" class="problem" role="alert">${PROBLEMS[problem]}</p>` : null}
            <button class="primary">Continue</button>
          </form>
          <p class="muted">Never type a code that someone sent you: it would let them into your account.</p>`,
        problem ? 400 : 200,
      ),

    /** `isHere` when the program is on the same computer, which nobody has to make sure of with a code then. */
    signInFirst: (signIn: SignIn, hasFailed: boolean, isHere = false) =>
      whole(
        'Sign in to the game',
        html`${
            isHere
              ? html`<p>Pawfire on this computer wants to sign in.</p>`
              : html`<p>Pawfire on ${DEVICES[signIn.device]} wants to sign in. It shows this code:</p>
                  ${codeOf(signIn)}`
          }
          <a class="button primary" href="/api/auth/discord/program">${DISCORD} Continue with Discord</a>
          ${hasFailed && html`<p class="problem" role="alert">Signing in didn't work. Please try again.</p>`}
          ${!isHere && html`<p class="muted">You'll be asked once more after that, before the game gets into your account.</p>`}
          ${terms}`,
      ),

    /** For the program on the same computer. */
    continueHere: (signIn: SignIn, account: SignedIn) =>
      whole(
        'Sign in to the game',
        html`<p>Pawfire on this computer wants to sign in with this account:</p>
          ${personOf(account)}
          <form method="post" action="${LINK}/answer" class="answers">
            <input type="hidden" name="code" value="${signIn.code}" />
            <input type="hidden" name="account" value="${account.id}" />
            <button name="answer" value="yes" class="primary">Continue</button>
            <button name="answer" value="no">Cancel</button>
          </form>`,
      ),

    /** `isApart` when the program is somewhere else than this browser. */
    ask: (signIn: SignIn, account: SignedIn, isApart: boolean) =>
      whole(
        'Is this your game?',
        html`<p>Pawfire on ${DEVICES[signIn.device]} wants to get into your account. Does it show this code?</p>
          ${codeOf(signIn)} ${personOf(account)}
          ${
            isApart &&
            html`<p class="warning" role="alert">
              That game is in another network than you are now. If it isn't in front of you, say no.
            </p>`
          }
          <form method="post" action="${LINK}/answer" class="answers">
            <input type="hidden" name="code" value="${signIn.code}" />
            <input type="hidden" name="account" value="${account.id}" />
            <input type="hidden" name="${COMPARED}" value="yes" />
            <button name="answer" value="yes" class="primary">Yes, sign in</button>
            <button name="answer" value="no">No</button>
          </form>
          <p class="muted">Did someone send you here? Then say no, or they get into your account.</p>`,
      ),

    /** `here` is where the same camp is in the browser. */
    onTheWay: (camp: string, here: string) =>
      whole(
        'On your way',
        html`<p>Pawfire is open on your computer and takes you to <strong>${camp}</strong>. You can close this page.</p>
          <a class="button" href="${here}">Play in the browser instead</a>`,
      ),

    done: () =>
      whole('You are signed in', html`<p>Go back to the game, it goes on there. You can close this page.</p>`),
    declined: () =>
      whole('Nobody was signed in', html`<p>That game stays out of your account. You can close this page.</p>`),
    connected: () =>
      whole('Your Discord is connected', html`<p>Go back to the game, it goes on there. You can close this page.</p>`),
    notConnected: () =>
      whole(
        'Nothing was connected',
        html`<p>Go back to the game to see why, or to try again. You can close this page.</p>`,
      ),
    broken: () =>
      whole(
        "That didn't work",
        html`<p>Something went wrong here. Please try again in a moment.</p>
          <a class="button" href="${LINK}">Try again</a>`,
        503,
      ),
  };
}

const serve = (path: string, type: string, lasts: string) => ({
  GET: () => new Response(Bun.file(path), { headers: { 'Content-Type': type, 'Cache-Control': lasts } }),
});
const font = (path: string) =>
  serve(fileURLToPath(import.meta.resolve(path)), 'font/woff2', 'public, max-age=31536000, immutable');
/** What the pages look like. */
export const lookRoutes: Routes = {
  [`${LINK}/style.css`]: serve(fileURLToPath(new URL('./pages.css', import.meta.url)), 'text/css', 'no-cache'),
  [`${LINK}/logo.svg`]: serve(fileURLToPath(new URL('./logo.svg', import.meta.url)), 'image/svg+xml', 'no-cache'),
  [`${LINK}/fredoka.woff2`]: font('@fontsource-variable/fredoka/files/fredoka-latin-wght-normal.woff2'),
  [`${LINK}/nunito.woff2`]: font('@fontsource-variable/nunito/files/nunito-latin-wght-normal.woff2'),
};
