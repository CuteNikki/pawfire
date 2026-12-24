import { Resvg } from '@resvg/resvg-js';

export const svg = (w: number, h: number, inside: string) =>
  `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 ${w} ${h}">${inside}</svg>`;
export const png = (source: string, width: number) =>
  new Resvg(source, { fitTo: { mode: 'width', value: width } }).render().asPng();
