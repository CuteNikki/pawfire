// The game's server, for taking pictures. With a SEED, everyone's camp is on the small island made out of it.
import { EVERYONES_CAMP, MAX_PLAYERS } from '../../packages/shared/src';

const seed = process.env['SEED'];
if (seed) Object.assign(EVERYONES_CAMP, { code: 'CAMERA', seed: Number(seed), size: MAX_PLAYERS });
await import('../../apps/server/src/index');
