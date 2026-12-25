import * as THREE from 'three';

/** Paints every corner of a geometry in one color, for merging shapes of different colors into one mesh. */
export function painted(geometry: THREE.BufferGeometry, color: THREE.ColorRepresentation) {
  const { r, g, b } = new THREE.Color(color);
  const { count } = geometry.getAttribute('position');
  const colors = new Float32Array(count * 3);
  for (let i = 0; i < count; i++) colors.set([r, g, b], i * 3);
  return geometry.setAttribute('color', new THREE.BufferAttribute(colors, 3));
}
