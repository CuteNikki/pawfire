// The game's server, for taking pictures. With a SEED, everyone's camp is on the medium island made out of it.
import { EVERYONES_CAMP } from '../../packages/shared/src';

const seed = process.env['SEED'];
if (seed) Object.assign(EVERYONES_CAMP, { island: 'medium', seed: Number(seed) });
await import('../../apps/server/src/index');
