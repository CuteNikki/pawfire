import * as THREE from 'three';

import { SHADOW_DEPTH } from './toon';

/** How much finer the shadows close by are than those further out. */
const FINER = 4;
/** The two of them lie side by side in one picture. */
const SIDE_BY_SIDE = new THREE.Vector2(2, 1);
const VIEWPORTS = [new THREE.Vector4(0, 0, 1, 1), new THREE.Vector4(1, 0, 1, 1)];
const LAYERS = VIEWPORTS.length;

/**
 * Shadows of the sun around a spot, in two layers with as many pixels each: a fine one close by, and one that
 * reaches further. A spot only looks at the layer it's in, so the fine one costs little more than drawing it.
 */
export class LayeredShadow extends THREE.LightShadow<THREE.OrthographicCamera> {
  readonly isDirectionalLightShadow = true;
  /** What they're around. */
  readonly center = new THREE.Vector3();
  /** How far they reach, in metres. */
  reach = 1;
  /** Whether the layer that reaches further is drawn along with the fine one, or stays as it is. */
  readonly coarse = { autoUpdate: true };
  /** The picture that has both of them. */
  private drawn: THREE.LightShadow['map'] = null;
  private layers = VIEWPORTS.map(() => ({
    camera: new THREE.OrthographicCamera(),
    frustum: new THREE.Frustum(),
  }));

  constructor() {
    super(new THREE.OrthographicCamera());
  }

  override getViewportCount() {
    return this.coarse.autoUpdate || this.needsUpdate || this.map !== this.drawn ? LAYERS : 1;
  }

  override getFrameExtents() {
    return SIDE_BY_SIDE;
  }

  override getViewport(layer: number) {
    return VIEWPORTS[layer] ?? super.getViewport(layer);
  }

  getCamera(layer = 0) {
    return this.layers[layer]?.camera ?? this.camera;
  }

  override getFrustum(layer = 0) {
    return this.layers[layer]?.frustum ?? super.getFrustum();
  }

  override updateMatrices(light: THREE.Light) {
    if (!(light instanceof THREE.DirectionalLight) || !this.map) return;
    const { map, mapSize } = this;
    const isAll = this.getViewportCount() === LAYERS;
    // Only the fine one is wiped then, and both stay around the same spot
    map.scissorTest = !isAll;
    map.scissor.set(0, 0, mapSize.x, mapSize.y);
    if (!isAll) return;
    this.drawn = map;
    const towards = new THREE.Vector3().setFromMatrixPosition(light.matrixWorld);
    towards.sub(new THREE.Vector3().setFromMatrixPosition(light.target.matrixWorld)).normalize();
    const turned = new THREE.Matrix4().lookAt(towards, new THREE.Vector3(), new THREE.Vector3(0, 1, 0));
    // In whole pixels, as shadows that slide along with every movement shimmer at their edges. Those of the
    // coarse layer are a whole number of fine ones.
    const pixel = (this.reach * 2) / this.mapSize.x;
    const at = this.center.clone().applyMatrix4(turned.clone().transpose());
    at.set(Math.round(at.x / pixel) * pixel, Math.round(at.y / pixel) * pixel, at.z + SHADOW_DEPTH / 2);
    at.applyMatrix4(turned);

    this.layers.forEach(({ camera, frustum }, i) => {
      const reach = i === 0 ? this.reach / FINER : this.reach;
      camera.left = camera.bottom = -reach;
      camera.right = camera.top = reach;
      camera.near = 0;
      camera.far = SHADOW_DEPTH;
      camera.position.copy(at);
      camera.quaternion.setFromRotationMatrix(turned);
      camera.updateProjectionMatrix();
      camera.updateMatrixWorld();
      frustum.setFromProjectionMatrix(
        new THREE.Matrix4().multiplyMatrices(camera.projectionMatrix, camera.matrixWorldInverse),
      );
      // The fine layer is the middle of the coarse one, so the shader needs no more than this
      if (i === LAYERS - 1)
        this.matrix.copy(FROM_0_TO_1).multiply(camera.projectionMatrix).multiply(camera.matrixWorldInverse);
    });
  }
}

/** From the -1 to 1 that a camera draws in. */
const FROM_0_TO_1 = new THREE.Matrix4().makeTranslation(0.5, 0.5, 0.5).scale(new THREE.Vector3(0.5, 0.5, 0.5));

/** For the lights in every shader: how much sun gets to a spot, like `getShadow`. */
const GET_LAYERED_SHADOW = `
#if defined( USE_SHADOWMAP ) && NUM_DIR_LIGHT_SHADOWS > 0
  float getLayeredShadow( sampler2DShadow shadows, vec2 size, float intensity, float bias, float radius, vec4 coord ) {
    vec2 pixels = size * vec2( ${SIDE_BY_SIDE.x.toFixed(1)}, ${SIDE_BY_SIDE.y.toFixed(1)} );
    vec2 away = coord.xy - 0.5;
    vec2 closeBy = away * ${FINER.toFixed(1)};
    // From 0 to 1 at the end of each layer, which stays clear of the other one in the picture
    float leaves = smoothstep( 0.42, 0.48, max( abs( closeBy.x ), abs( closeBy.y ) ) );
    float ends = smoothstep( 0.42, 0.49, max( abs( away.x ), abs( away.y ) ) );
    float lit = 1.0;
    if ( leaves > 0.0 && ends < 1.0 ) {
      vec4 spot = vec4( away.x * 0.5 + 0.75, coord.yzw );
      lit = mix( getShadow( shadows, pixels, intensity, bias, radius, spot ), 1.0, ends );
    }
    if ( leaves < 1.0 ) {
      vec4 spot = vec4( closeBy.x * 0.5 + 0.25, closeBy.y + 0.5, coord.zw );
      lit = mix( getShadow( shadows, pixels, intensity, bias, radius, spot ), lit, leaves );
    }
    return lit;
  }
#endif`;

/** Makes all of the sun's shadows layered ones. */
function useLayers() {
  const chunks = THREE.ShaderChunk;
  // Already done, when this file reloads during development
  if (chunks.shadowmap_pars_fragment.includes('getLayeredShadow')) return;
  const call = 'getShadow( directionalShadowMap';
  if (!chunks.lights_fragment_begin.includes(call)) {
    throw new Error('This version of Three.js applies shadows in another way');
  }
  chunks.shadowmap_pars_fragment += GET_LAYERED_SHADOW;
  chunks.lights_fragment_begin = chunks.lights_fragment_begin.replaceAll(
    call,
    'getLayeredShadow( directionalShadowMap',
  );
}
useLayers();
