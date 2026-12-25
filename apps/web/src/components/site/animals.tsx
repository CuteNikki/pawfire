import { Arrives } from './arrives';
import { Dresser } from './dresser';
import { SectionTitle } from './section';

export const Animals = () => (
  <section id='animals' className='shell part'>
    <SectionTitle lines={['Thirteen animals.', 'Dressed your way.']}>
      Pick who you want to be, then change everything from the ears to the socks.
    </SectionTitle>
    <Arrives turn={1} className='grid overflow-hidden rounded-xl border bg-card lg:grid-cols-[1fr_1.1fr]'>
      <Dresser />
    </Arrives>
  </section>
);
