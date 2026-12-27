import { expect, test } from 'bun:test';
import { renderToStaticMarkup } from 'react-dom/server';

import { Panels } from './panels';
import { useIsShown } from './shown';

const Says = () => (useIsShown() ? 'up to date' : 'waits');

test('all tabs are there, and only the one that is shown has to be up to date', () => {
  const panels = ['Camp', 'People', 'History'].map((name) => ({ name, content: <Says /> }));
  const page = renderToStaticMarkup(<Panels panels={panels} />);
  expect(page.match(/up to date|waits/g)).toEqual(['up to date', 'waits', 'waits']);
  expect(renderToStaticMarkup(<Panels panels={panels.slice(2)} />)).toContain('up to date');
});
