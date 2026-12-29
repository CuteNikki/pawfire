// Before the server that tools/pair.ts starts: nobody goes too far or does too much there, as the steps put both players wherever
// they want them
import { DistanceBudget } from '../../../packages/shared/src';
import { RateLimit } from '../../../apps/server/src/rate-limit';

DistanceBudget.prototype.spend = () => true;
RateLimit.prototype.take = () => true;
