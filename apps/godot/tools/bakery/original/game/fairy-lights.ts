import * as THREE from 'three';

import { fogUniforms, LOST_IN_FOG } from './in-fog';
import { CLEARS } from './outside';
import { changeShader, hiddenAt, seeThrough, type Air } from './scatter';
import { sharedTime } from './shared-time';

export interface Bulb {
  at: THREE.Vector3;
  color: string;
  /** Its radius, in metres. */
  size: number;
  /** How big its glow is, in metres. */
  glow?: number;
  /** The only way it shines, for one that isn't seen from behind. */
  faces?: THREE.Vector3;
}

const GLOW = 0.55;
/** How much of their glow is left by day. */
const BY_DAY = 0.14;

/**
 * Small bulbs that shine by themselves and twinkle a little, each in its own time, with a soft glow around them. With
 * `air`, those between the camera and the player give way, along with what they hang on.
 */
export class FairyLights {
  readonly root = new THREE.Group();
  private bulbs: THREE.InstancedMesh;
  private glows: THREE.Points<THREE.BufferGeometry, THREE.ShaderMaterial>;
  private uniforms = { ...fogUniforms(), time: { value: 0 }, bright: { value: 1 }, pixels: { value: 1 } };

  constructor(random: () => number, bulbs: readonly Bulb[], air: Air | null = null) {
    const { time } = this.uniforms;
    const beats = new Float32Array(bulbs.map(() => random() * 100));
    const shape = new THREE.SphereGeometry(1, 10, 8);
    shape.setAttribute('beat', new THREE.InstancedBufferAttribute(beats, 1));
    const material = changeShader(new THREE.MeshBasicMaterial(), 'twinkle', (shader) => {
      shader.uniforms.time = time;
      shader.vertexShader = shader.vertexShader
        .replace('#include <common>', '#include <common>\nattribute float beat;\nuniform float time;')
        .replace(
          '#include <color_vertex>',
          '#include <color_vertex>\nvColor.rgb *= 0.86 + 0.24 * sin(time * 1.7 + beat);',
        );
    });
    if (air) seeThrough(material, air, CLEARS.usual.closest);
    this.bulbs = new THREE.InstancedMesh(shape, material, bulbs.length);
    const matrix = new THREE.Matrix4();
    bulbs.forEach(({ at, color, size }, i) => {
      this.bulbs.setMatrixAt(i, matrix.makeScale(size, size * 1.25, size).setPosition(at));
      this.bulbs.setColorAt(i, new THREE.Color(color));
    });

    const geometry = new THREE.BufferGeometry();
    geometry.setAttribute(
      'position',
      new THREE.Float32BufferAttribute(
        bulbs.flatMap(({ at }) => [...at]),
        3,
      ),
    );
    geometry.setAttribute(
      'color',
      new THREE.Float32BufferAttribute(
        bulbs.flatMap(({ color }) => [...new THREE.Color(color)]),
        3,
      ),
    );
    geometry.setAttribute('beat', new THREE.BufferAttribute(beats, 1));
    geometry.setAttribute(
      'size',
      new THREE.Float32BufferAttribute(
        bulbs.map(({ glow = GLOW }) => glow),
        1,
      ),
    );
    geometry.setAttribute(
      'faces',
      new THREE.Float32BufferAttribute(
        bulbs.flatMap(({ faces }) => (faces ? [...faces] : [0, 0, 0])),
        3,
      ),
    );
    this.glows = new THREE.Points(
      geometry,
      new THREE.ShaderMaterial({
        transparent: true,
        depthWrite: false,
        blending: THREE.AdditiveBlending,
        vertexColors: true,
        fog: true,
        uniforms: { ...this.uniforms, ...(air && { sight: air.sight }) },
        vertexShader: `
          attribute float beat;
          attribute float size;
          attribute vec3 faces;
          uniform float time;
          uniform float bright;
          uniform float pixels;
          varying vec3 glow;
          ${air ? `uniform vec3 sight;\n${hiddenAt(CLEARS.usual.closest)}` : ''}
          #include <fog_pars_vertex>
          void main() {
            vec4 mvPosition = modelViewMatrix * vec4(position, 1.0);
            float shown = ${air ? '1.0 - hiddenAt(-mvPosition.xyz, sight)' : '1.0'};
            // In front of its bulb, which would hide half of it
            mvPosition.xyz *= 1.0 - 0.15 / max(0.5, -mvPosition.z);
            glow = color * bright * shown * (0.8 + 0.3 * sin(time * 1.7 + beat));
            // Less and less from the side
            vec3 way = normalize(cameraPosition - (modelMatrix * vec4(position, 1.0)).xyz);
            if (dot(faces, faces) > 0.0) glow *= smoothstep(0.45, 0.95, dot(faces, way));
            gl_Position = projectionMatrix * mvPosition;
            gl_PointSize = pixels * size * projectionMatrix[1][1] / max(0.3, -mvPosition.z);
            #include <fog_vertex>
          }`,
        fragmentShader: `
          varying vec3 glow;
          #include <fog_pars_fragment>
          void main() {
            float away = min(1.0, length(gl_PointCoord - 0.5) * 2.0);
            gl_FragColor = vec4(glow * pow(1.0 - away, 2.4) * 0.5, 1.0);
            #include <colorspace_fragment>
            ${LOST_IN_FOG}
          }`,
      }),
    );
    // After the sea, which would be painted over them otherwise
    this.glows.renderOrder = 1;
    this.root.add(this.bulbs, this.glows);
  }

  /** `dark` goes from 0 by day to 1 at night, and `height` is how many pixels high the picture is. */
  update(dark: number, height: number) {
    const { time, bright, pixels } = this.uniforms;
    time.value = sharedTime.short;
    bright.value = THREE.MathUtils.lerp(BY_DAY, 1, dark);
    pixels.value = height / 2;
  }

  dispose() {
    this.bulbs.dispose();
    this.glows.material.dispose();
  }
}
