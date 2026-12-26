import { expect, test } from 'bun:test';

import { shortCard } from './card-clock';

test('a graphics card goes by its own name', () => {
  const names = {
    'ANGLE (NVIDIA, NVIDIA GeForce RTX 5070 Ti/PCIe/SSE2, OpenGL 4.5.0)': 'GeForce RTX 5070 Ti',
    'ANGLE (NVIDIA, NVIDIA GeForce RTX 3060 (0x00002504) Direct3D11 vs_5_0 ps_5_0, D3D11)': 'GeForce RTX 3060',
    'ANGLE (NVIDIA, Vulkan 1.4.312 (NVIDIA NVIDIA GeForce RTX 5070 Ti (0x00002C05)), NVIDIA)': 'GeForce RTX 5070 Ti',
    'ANGLE (Apple, ANGLE Metal Renderer: Apple M2, Unspecified Version)': 'Apple M2',
    'NVIDIA GeForce GTX 980, or similar': 'GeForce GTX 980',
    'Apple GPU': 'Apple GPU',
  };
  expect(Object.keys(names).map(shortCard)).toEqual(Object.values(names));
});
