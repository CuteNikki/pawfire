import * as THREE from 'three';

import { EMOTE_SECONDS, RUN_SPEED, type Emote, type Fur } from '@campfire/shared';

import { FUR_COLORS } from './furs';
import { drawn, outlined, toon } from './toon';

const HEAD = { x: 0.37, y: 0.315, z: 0.33 };
const HEAD_Y = 0.83;
const BODY_Y = 0.2;
const INK = '#33242e';

type Face = 'open' | 'closed' | 'happy' | 'joy';

/** The part of the head the face is drawn on, in degrees. */
const FACE_AREA = { width: 150, height: 110 };
const FACE_PIXELS = 7;

/** Draws a face. 0, 0 is the middle of the head's front and one unit is a degree, with y up. */
function drawFace(face: Face) {
  return drawn(FACE_AREA.width * FACE_PIXELS, FACE_AREA.height * FACE_PIXELS, (context) => {
    context.scale(FACE_PIXELS, FACE_PIXELS);
    context.translate(FACE_AREA.width / 2, FACE_AREA.height / 2);
    context.scale(1, -1);
    context.lineCap = 'round';
    context.lineJoin = 'round';
    context.strokeStyle = INK;

    const oval = (x: number, y: number, width: number, height: number, color: string) => {
      context.fillStyle = color;
      context.beginPath();
      context.ellipse(x, y, width, height, 0, 0, Math.PI * 2);
      context.fill();
    };

    for (const side of [-1, 1]) {
      oval(side * 43, -15, 9, 6, 'rgb(240 110 110 / 0.45)');
      for (const [x, y] of [
        [38, -13],
        [43, -17],
        [47, -12],
      ] as const) {
        oval(side * x, y, 1.1, 1.1, 'rgb(120 55 45 / 0.6)');
      }

      context.lineWidth = 2.8;
      context.beginPath();
      if (face === 'open') {
        oval(side * 28, 0, 6.6, 9.2, INK);
        oval(side * 28 - 2, 4, 2.6, 3, '#fff');
        oval(side * 28 + 2.4, -4, 1.3, 1.5, '#fff');
      } else if (face === 'closed') {
        context.ellipse(side * 28, 0, 7, 3.5, 0, Math.PI, Math.PI * 2);
        context.stroke();
      } else {
        context.ellipse(side * 28, -3, 7, 7, 0, 0, Math.PI);
        context.stroke();
      }
    }

    context.fillStyle = '#d9707a';
    context.beginPath();
    context.moveTo(-3.6, -9);
    context.quadraticCurveTo(0, -7.5, 3.6, -9);
    context.quadraticCurveTo(2, -13, 0, -13);
    context.quadraticCurveTo(-2, -13, -3.6, -9);
    context.fill();

    if (face === 'joy') {
      context.beginPath();
      context.moveTo(-10, -17);
      context.quadraticCurveTo(0, -14, 10, -17);
      context.bezierCurveTo(10, -34, -10, -34, -10, -17);
      context.fillStyle = '#5b2430';
      context.fill();
      context.save();
      context.clip();
      oval(0, -30, 8, 6, '#ec7f86');
      context.restore();
      context.lineWidth = 2;
      context.stroke();
    } else {
      context.lineWidth = 2.2;
      context.beginPath();
      context.moveTo(-8, -16);
      context.quadraticCurveTo(-4.5, -21, 0, -16.5);
      context.quadraticCurveTo(4.5, -21, 8, -16);
      context.moveTo(0, -13);
      context.lineTo(0, -16.5);
      context.stroke();
    }
  });
}

/** The head's coat all the way around: muzzle, forehead flame and a few stripes at the back. */
function drawCoat(fur: Fur) {
  const { coat, light, mark } = FUR_COLORS[fur];
  return drawn(1024, 512, (context) => {
    context.fillStyle = coat;
    context.fillRect(0, 0, 1024, 512);
    // The front of a sphere is a quarter of the way along its texture
    context.scale(1024 / 360, 512 / 180);
    context.translate(90, 90);
    context.scale(1, -1);

    context.fillStyle = light;
    context.beginPath();
    context.ellipse(0, -30, 36, 24, 0, 0, Math.PI * 2);
    context.fill();

    context.fillStyle = mark;
    context.beginPath();
    context.moveTo(2, 58);
    context.bezierCurveTo(4, 46, 15, 42, 13, 29);
    context.bezierCurveTo(11, 17, -11, 17, -13, 29);
    context.bezierCurveTo(-14, 37, -7, 39, -7, 46);
    context.bezierCurveTo(-3, 45, 1, 50, 2, 58);
    context.fill();
    context.fillStyle = light;
    context.beginPath();
    context.moveTo(0, 38);
    context.bezierCurveTo(8, 30, 6, 23, 0, 23);
    context.bezierCurveTo(-6, 23, -8, 30, 0, 38);
    context.fill();
  });
}

interface Shapes {
  head: THREE.BufferGeometry;
  face: THREE.BufferGeometry;
  ear: THREE.BufferGeometry;
  innerEar: THREE.BufferGeometry;
  body: THREE.BufferGeometry;
  belly: THREE.BufferGeometry;
  arm: THREE.BufferGeometry;
  leg: THREE.BufferGeometry;
  scarf: THREE.BufferGeometry;
  scarfTip: THREE.BufferGeometry;
  tail: THREE.BufferGeometry[];
}

function makeShapes(): Shapes {
  const degrees = Math.PI / 180;
  const face = new THREE.SphereGeometry(
    1.004,
    48,
    32,
    (90 - FACE_AREA.width / 2) * degrees,
    FACE_AREA.width * degrees,
    (90 - FACE_AREA.height / 2) * degrees,
    FACE_AREA.height * degrees,
  ).scale(HEAD.x, HEAD.y, HEAD.z);

  const profile = [
    [0, 0],
    [0.13, 0.01],
    [0.205, 0.07],
    [0.22, 0.15],
    [0.205, 0.25],
    [0.16, 0.34],
    [0.12, 0.4],
    [0, 0.42],
  ].map(([x, y]) => new THREE.Vector2(x, y));
  const body = new THREE.LatheGeometry(new THREE.SplineCurve(profile).getPoints(24), 32).scale(1, 1, 0.9);

  return {
    head: new THREE.SphereGeometry(1, 48, 32).scale(HEAD.x, HEAD.y, HEAD.z),
    face,
    ear: roundedCone(0.145, 0.27).scale(1, 1, 0.5),
    innerEar: roundedCone(0.092, 0.19).scale(1, 1, 0.3),
    body,
    belly: new THREE.SphereGeometry(1, 32, 24).scale(0.145, 0.16, 0.06),
    arm: new THREE.CapsuleGeometry(0.068, 0.19, 8, 20).translate(0, -0.12, 0),
    leg: new THREE.CapsuleGeometry(0.086, 0.06, 8, 20).translate(0, -0.09, 0),
    scarf: new THREE.TorusGeometry(0.155, 0.05, 12, 32).rotateX(Math.PI / 2).scale(1, 1.1, 0.95),
    scarfTip: new THREE.ConeGeometry(0.13, 0.19, 4, 1).rotateX(Math.PI).scale(1, 1, 0.3),
    tail: [0.062, 0.078, 0.094, 0.102, 0.082].map((radius) => new THREE.SphereGeometry(radius, 20, 16)),
  };
}

function roundedCone(radius: number, height: number) {
  const points = new THREE.QuadraticBezierCurve(
    new THREE.Vector2(radius, 0),
    new THREE.Vector2(radius * 0.72, height * 0.72),
    new THREE.Vector2(0.018, height),
  ).getPoints(12);
  return new THREE.LatheGeometry([new THREE.Vector2(0, 0), ...points, new THREE.Vector2(0, height + 0.008)], 24);
}

// Every cat is made of the same shapes and paints, built when the first one appears
let shapes: Shapes | undefined;
const faces = new Map<Face, THREE.Texture>();
const coats = new Map<Fur, ReturnType<typeof makePaints>>();

function makePaints(fur: Fur) {
  const colors = FUR_COLORS[fur];
  return {
    head: toon({ map: drawCoat(fur) }),
    coat: toon({ color: colors.coat }),
    light: toon({ color: colors.light }),
    mark: toon({ color: colors.mark }),
    scarf: toon({ color: colors.scarf }),
    pink: toon({ color: '#eb9a9c' }),
  };
}

function getFace(face: Face) {
  let texture = faces.get(face);
  if (!texture) faces.set(face, (texture = drawFace(face)));
  return texture;
}

function getPaints(fur: Fur) {
  let paints = coats.get(fur);
  if (!paints) coats.set(fur, (paints = makePaints(fur)));
  return paints;
}

/** Everything that moves, as one set of numbers, so any pose can blend into any other. */
const REST = {
  hop: 0,
  lean: 0,
  sway: 0,
  twist: 0,
  squash: 0,
  nod: 0,
  tilt: 0,
  leftArm: 0.22,
  rightArm: 0.22,
  leftArmSwing: 0,
  rightArmSwing: 0,
  leftLeg: 0,
  rightLeg: 0,
  legSpread: 0,
  tailLift: 0.35,
  tailWag: 0,
};
type Joints = typeof REST;

export interface CatState {
  speed: number;
  grounded: boolean;
}

export class Cat {
  readonly root = new THREE.Group();
  private hips = new THREE.Group();
  private head = new THREE.Group();
  private leftArm = new THREE.Group();
  private rightArm = new THREE.Group();
  private leftLeg = new THREE.Group();
  private rightLeg = new THREE.Group();
  private tail: THREE.Group[] = [];
  private face: THREE.MeshToonMaterial;

  private joints: Joints = { ...REST };
  private time = Math.random() * 10;
  private stride = 0;
  private nextBlink = 2;
  private emote: Emote | null = null;
  private emoteTime = 0;

  constructor(fur: Fur) {
    shapes ??= makeShapes();
    const parts = shapes;
    const paints = getPaints(fur);

    this.face = toon({ map: getFace('open'), transparent: true, depthWrite: false });
    this.head.add(outlined(parts.head, paints.head), new THREE.Mesh(parts.face, this.face));
    for (const side of [-1, 1]) {
      const ear = new THREE.Group();
      ear.position.set(side * 0.215, 0.185, 0.01);
      ear.rotation.set(-0.05, 0, side * -0.42);
      const inner = new THREE.Mesh(parts.innerEar, paints.pink);
      inner.position.set(0, 0.025, 0.052);
      ear.add(outlined(parts.ear, side === 1 ? paints.mark : paints.coat), inner);
      this.head.add(ear);
    }
    this.head.position.y = HEAD_Y - BODY_Y;

    const belly = new THREE.Mesh(parts.belly, paints.light);
    belly.position.set(0, 0.17, 0.158);
    const scarf = outlined(parts.scarf, paints.scarf);
    scarf.position.y = 0.36;
    const scarfTip = outlined(parts.scarfTip, paints.scarf);
    scarfTip.position.set(0, 0.265, 0.2);
    scarfTip.rotation.x = -0.12;
    this.hips.add(outlined(parts.body, paints.coat), belly, scarf, scarfTip, this.head);

    const limbs = [
      [this.leftArm, parts.arm, 0.165, 0.3],
      [this.rightArm, parts.arm, -0.165, 0.3],
      [this.leftLeg, parts.leg, 0.105, 0.05],
      [this.rightLeg, parts.leg, -0.105, 0.05],
    ] as const;
    for (const [joint, geometry, x, y] of limbs) {
      joint.position.set(x, y, 0);
      joint.add(outlined(geometry, paints.coat));
      this.hips.add(joint);
    }

    let parent: THREE.Object3D = this.hips;
    parts.tail.forEach((geometry, i) => {
      const joint = new THREE.Group();
      joint.position.set(0, i === 0 ? 0.1 : 0.085, i === 0 ? -0.2 : 0);
      joint.add(outlined(geometry, i === parts.tail.length - 1 ? paints.light : paints.coat));
      parent.add(joint);
      this.tail.push(joint);
      parent = joint;
    });

    this.root.add(this.hips);
    this.apply();
  }

  get currentEmote() {
    return this.emote;
  }

  play(emote: Emote) {
    this.emote = emote;
    this.emoteTime = 0;
  }

  /** Ends an emote that would otherwise go on, as sitting does. */
  stopLooping() {
    if (this.emote && EMOTE_SECONDS[this.emote] === null) this.emote = null;
  }

  update(state: CatState, seconds: number) {
    this.time += seconds;
    this.emoteTime += seconds;
    const length = this.emote && EMOTE_SECONDS[this.emote];
    if (length && this.emoteTime > length) this.emote = null;

    const target = this.pose(state, seconds);
    const blend = 1 - Math.exp(-14 * seconds);
    for (const key of Object.keys(target) as (keyof Joints)[]) {
      this.joints[key] += (target[key] - this.joints[key]) * blend;
    }
    this.apply();
    this.updateFace(seconds);
  }

  private pose({ speed, grounded }: CatState, seconds: number): Joints {
    const { sin, abs, PI } = Math;
    const pose = { ...REST };
    pose.squash = sin(this.time * 2.2) * 0.012;
    pose.tailWag = sin(this.time * 1.7) * 0.16;

    if (!grounded) {
      Object.assign(pose, { leftArm: 1.5, rightArm: 1.5, leftLeg: -0.5, rightLeg: 0.5, squash: 0.06, tailLift: 0 });
    } else if (speed > 0.1) {
      const effort = Math.min(1, speed / RUN_SPEED);
      this.stride += seconds * (5 + speed * 1.7);
      const swing = sin(this.stride) * (0.45 + effort * 0.55);
      pose.leftLeg = swing;
      pose.rightLeg = -swing;
      pose.leftArmSwing = -swing * 0.9;
      pose.rightArmSwing = swing * 0.9;
      pose.leftArm = pose.rightArm = 0.25 + effort * 0.3;
      pose.hop = abs(sin(this.stride)) * (0.025 + effort * 0.04);
      pose.lean = effort * 0.2;
      pose.nod = effort * -0.12;
      pose.sway = sin(this.stride) * 0.05;
      pose.tailWag = sin(this.stride) * 0.25;
      pose.tailLift = 0.35 - effort * 0.3;
    }

    const beat = this.emoteTime * PI * 2;
    switch (this.emote) {
      case 'wave':
        // Out to the side and forward, as straight up the head would hide it
        pose.rightArm = 2.05 + sin(beat * 2.2) * 0.32;
        pose.rightArmSwing = 0.6;
        pose.tilt = 0.14;
        break;
      case 'cheer':
        pose.leftArm = pose.rightArm = 2.1 + sin(beat * 2) * 0.2;
        pose.leftArmSwing = pose.rightArmSwing = 0.5;
        pose.hop = abs(sin(beat * 1.1)) * 0.22;
        pose.nod = -0.12;
        break;
      case 'laugh':
        pose.nod = -0.32 + sin(beat * 4) * 0.05;
        pose.hop = abs(sin(beat * 2)) * 0.025;
        pose.leftArm = pose.rightArm = 0.2;
        pose.leftArmSwing = pose.rightArmSwing = -0.9;
        pose.lean = -0.1;
        break;
      case 'dance': {
        const side = sin(beat * 1.05);
        pose.sway = side * 0.16;
        pose.twist = side * 0.35;
        pose.tilt = side * -0.2;
        pose.hop = abs(sin(beat * 1.05)) * 0.07;
        pose.leftArm = 1.5 + side * 0.9;
        pose.rightArm = 1.5 - side * 0.9;
        pose.leftLeg = side * 0.35;
        pose.rightLeg = side * -0.35;
        pose.tailWag = side * 0.45;
        break;
      }
      case 'sit':
        pose.hop = -0.13;
        pose.leftLeg = pose.rightLeg = -1.45;
        pose.legSpread = 0.3;
        pose.leftArmSwing = pose.rightArmSwing = -0.35;
        pose.lean = -0.06;
        pose.tailLift = 0.05;
        break;
    }
    return pose;
  }

  private apply() {
    const { joints } = this;
    this.hips.position.y = BODY_Y + joints.hop;
    this.hips.rotation.set(joints.lean, joints.twist, joints.sway);
    this.hips.scale.set(1 - joints.squash / 2, 1 + joints.squash, 1 - joints.squash / 2);
    this.head.rotation.set(joints.nod, 0, joints.tilt);
    this.leftArm.rotation.set(joints.leftArmSwing, 0, joints.leftArm);
    this.rightArm.rotation.set(joints.rightArmSwing, 0, -joints.rightArm);
    this.leftLeg.rotation.set(joints.leftLeg, joints.legSpread, 0, 'YXZ');
    this.rightLeg.rotation.set(joints.rightLeg, -joints.legSpread, 0, 'YXZ');
    this.tail.forEach((joint, i) => {
      joint.rotation.x = i === 0 ? -1.15 + joints.tailLift : joints.tailLift;
      joint.rotation.z = joints.tailWag * (0.4 + i * 0.2);
    });
  }

  private updateFace(seconds: number) {
    this.nextBlink -= seconds;
    if (this.nextBlink < -0.12) this.nextBlink = 2 + Math.random() * 4;
    let face: Face = this.nextBlink < 0 ? 'closed' : 'open';
    if (this.emote === 'wave' || this.emote === 'dance') face = 'happy';
    if (this.emote === 'laugh' || this.emote === 'cheer') face = 'joy';
    this.face.map = getFace(face);
  }

  dispose() {
    this.root.removeFromParent();
    this.face.dispose();
  }
}

/** Frees what all cats share. */
export function disposeCats() {
  if (shapes) {
    for (const shape of Object.values(shapes).flat()) shape.dispose();
    shapes = undefined;
  }
  for (const texture of faces.values()) texture.dispose();
  faces.clear();
  for (const paints of coats.values()) {
    paints.head.map?.dispose();
    for (const paint of Object.values(paints)) paint.dispose();
  }
  coats.clear();
}
