import { expect, test } from 'bun:test';

import { land } from './here';
import { LogTop } from './wood';

test('ladybugs walk right on top of a log, and measure it only once', () => {
  const logs = land.props.filter(({ kind }) => kind === 'log');
  logs.slice(0, 3).forEach((log, i) => {
    const top = new LogTop(i, log);
    const spots = Array.from({ length: 200 }, (_, n) => {
      const [turn, away] = [n * 2.4, (n / 200) * 0.6];
      return [log.x + Math.sin(turn) * away, log.z + Math.cos(turn) * away] as const;
    });
    const off = spots.flatMap(([x, z]) => {
      const [height, real] = [top.at(x, z), top['measure'](x, z)];
      expect(height === null).toBe(real === null);
      return height === null || real === null ? [] : [Math.abs(height - real)];
    });
    expect(off.length).toBeGreaterThan(50);
    // Less than how thick their legs would be, but for the edges of a mushroom or a branch
    expect(off.toSorted((a, b) => a - b)[Math.floor(off.length * 0.9)]).toBeLessThan(0.005);
    const { size } = top['measured'];
    for (const [x, z] of spots) top.at(x, z);
    expect(top['measured'].size).toBe(size);
    top.dispose();
  });
});
