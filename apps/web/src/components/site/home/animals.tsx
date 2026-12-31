import { Dresser } from '../characters/dresser';
import { Arrives } from '../parts/arrives';
import { SectionTitle } from '../parts/section';

export const Animals = () => (
  <section className='shell part'>
    <SectionTitle
      lines={['Thirteen animals.', 'Dressed your way.']}
      more={{ href: '/characters', title: 'Meet all of them' }}
    >
      Pick who you want to be, then change everything from the ears to the socks.
    </SectionTitle>
    <Arrives turn={1} className='grid overflow-hidden rounded-xl border bg-card lg:grid-cols-[1fr_1.1fr]'>
      <Dresser />
    </Arrives>
  </section>
);
