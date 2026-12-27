// Characters that tools/pair.ts puts into both games. tests/cast.gd does the same in Godot, and says what a person can have.

export interface Person {
  look?: Record<string, string>;
  x: number;
  z: number;
  y?: number;
  yaw?: number;
  who?: string;
  emote?: string;
  times?: number;
  dance?: { seed: number; since?: number };
  seconds?: number;
  floatie?: boolean;
  state?: Record<string, unknown>;
  /** Which way is up from a slope, seen from them. */
  ground?: [number, number, number];
  burns?: boolean;
  pelt?: [number, number];
  talks?: number;
  after?: { at: number } & Partial<Person>;
  holds?: 'lantern' | 'torch' | 'snowball' | { rod: [number, number] } | { snack: object };
  face?: [string, string];
  distance?: number;
  crowded?: boolean;
}

/** Runs in Pawfire's page. */
export function cast(people: any[]) {
  const { game } = window as any;
  const Avatar = Object.getPrototypeOf(game.me).constructor;
  const Vector3 = game.me.cat.root.position.constructor;
  const [STEP, BEGINS] = [1 / 60, 1_000_000];
  for (const one of game.castHere ?? []) {
    game.scene.remove(one.cat.root, one.angler.root, one.lamp.root, one.skewer.root);
    one.dispose();
  }
  const camel = (name: string) => name.replace(/_[a-z]/g, (part) => part[1]!.toUpperCase());
  game.castHere = people.map((person) => {
    const one = new Avatar(person.look, '', 1);
    const { cat, lamp, angler, skewer, thrower } = one;
    game.scene.add(cat.root, angler.root, lamp.root, skewer.root);
    cat.setWho(person.who ?? 'test');
    cat.root.position.set(person.x, person.y, person.z);
    cat.root.rotation.y = person.yaw ?? 0;
    if (person.floatie) cat.setFloatie(true);
    const state: any = { speed: 0, grounded: true, above: 0, moment: BEGINS, ground: new Vector3(0, 1, 0) };
    const tell = (what: any) => {
      for (const [key, value] of Object.entries(what.state ?? {})) {
        if (key === 'is_on_ground') state.ground = value ? state.ground : undefined;
        else state[camel(key)] = key === 'above' && (value as number) < 0 ? null : value;
      }
      if (what.ground) state.ground = new Vector3(...what.ground).normalize();
      if (what.burns) cat.burn();
      if (what.pelt) cat.pelt(cat.root.position.clone().add(new Vector3(what.pelt[0], 0, what.pelt[1])));
      if (what.talks) cat.talk(what.talks);
      if (!what.emote) return;
      cat.play(what.emote, what.dance ? { seed: what.dance.seed, since: state.moment + (what.dance.since ?? 0) } : null, null, what.times ?? 1);
    };
    tell(person);
    const { holds } = person;
    if (holds === 'snowball') thrower.have();
    else if (typeof holds === 'string') lamp.hold();
    else if (holds?.rod) angler.cast({ x: holds.rod[0], z: holds.rod[1] }, true);
    else if (holds?.snack) skewer.take(holds.snack, true);
    const hasNoPaws = () => ['sleep', 'lie', 'lieLeft', 'lieBack', 'lieRight', 'pat', 'hug'].includes(cat.currentEmote) || cat.sinking !== null;
    const { after } = person;
    const steps = Math.round((person.seconds ?? 1) / STEP);
    for (let i = 0; i < steps; i++) {
      if (after && i === Math.round(after.at / STEP)) tell(after);
      state.moment = state.time = BEGINS + (i + 1) * STEP * 1000;
      lamp.reach(STEP, hasNoPaws());
      cat.update(state, STEP);
      cat.root.updateMatrixWorld(true);
      thrower.update(STEP, hasNoPaws());
      angler.update(STEP, game.splashes, hasNoPaws());
      skewer.update(STEP, state.time, hasNoPaws(), [cat]);
      lamp.update(STEP);
    }
    if (person.face) cat.paint.setFace(...person.face);
    if (person.distance !== undefined) for (let i = 0; i < 200; i++) cat.setDistance(person.distance, person.crowded ?? false);
    return one;
  });
}

/** Runs in Pawfire's page: the same as `numbers` in tests/cast.gd. */
export function numbersOf() {
  return (window as any).game.castHere.map(({ cat }: any) => {
    const { bones, tail, head, joints, face, doing } = cat;
    const back = cat.root.matrixWorld.clone().invert();
    const Vector3 = cat.root.position.constructor;
    const places = Object.entries({ ...bones, tail3: tail.bones[3] }).map(([name, bone]: any) => {
      const [at, ahead] = [new Vector3(), new Vector3(0, 0.1, 0.1)].map((spot) => spot.applyMatrix4(bone.matrixWorld).applyMatrix4(back));
      return [name, [...at!.toArray(), ...ahead!.toArray()]];
    });
    const ears = head.ears.flatMap(({ parts }: any) => parts.map(({ bone }: any) => bone.quaternion.toArray()));
    return { joints: { ...joints }, bones: Object.fromEntries(places), ears, face, way: doing.way };
  });
}

/** Says what's further apart than anyone could see, and returns how far the furthest is for each. */
export function compareCast(left: any[], right: any[], names: string[]) {
  const [JOINT, SPOT] = [0.02, 0.008];
  return left.map((one, i) => {
    const other = right[i];
    const wrong: string[] = [];
    if (one.way !== other.way || String(one.face) !== String(other.face)) wrong.push(`${one.way} ${one.face} / ${other.way} ${other.face}`);
    for (const [key, value] of Object.entries<number>(one.joints)) {
      if (!(Math.abs(value - other.joints[key]) < JOINT)) wrong.push(`${key} ${value.toFixed(3)} / ${other.joints[key]?.toFixed(3)}`);
    }
    for (const [key, value] of Object.entries<number[]>(one.bones)) {
      const off = Math.max(...value.map((number, at) => Math.abs(number - other.bones[key][at])));
      if (!(off < SPOT)) wrong.push(`${key} is ${off.toFixed(3)} m off`);
    }
    one.ears.forEach((turned: number[], ear: number) => {
      const off = Math.max(...turned.map((number, at) => Math.abs(number - other.ears[ear]?.[at])));
      if (!(off < JOINT)) wrong.push(`ear ${ear} ${off.toFixed(3)}`);
    });
    if (wrong.length) console.log(`${names[i] ?? i}: ${wrong.join(', ')}`);
    return wrong;
  });
}
