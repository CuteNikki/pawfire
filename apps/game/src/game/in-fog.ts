import * as THREE from 'three';

/**
 * For what shines, in a shader with three's own fog: it gets lost in it, instead of taking on its color like
 * everything else, which would only make a glow brighter.
 */
export const LOST_IN_FOG = `
  #ifdef USE_FOG
    gl_FragColor.a *= 1.0 - smoothstep(fogNear, fogFar, vFogDepth);
  #endif`;

/** The fog's uniforms, which three fills in for materials with `fog: true`. */
export const fogUniforms = () => THREE.UniformsUtils.clone(THREE.UniformsLib.fog);
