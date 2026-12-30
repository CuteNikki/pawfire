import * as THREE from 'three';

/** Rings from one end to the other, closed at both. `spot` puts a `part` of the way and of the way around somewhere. */
export function tube(rings: number, corners: number, spot: (part: number, turn: number) => THREE.Vector3) {
  const places: number[] = [];
  const index: number[] = [];
  for (let ring = 0; ring <= rings; ring++) {
    for (let corner = 0; corner <= corners; corner++) places.push(...spot(ring / rings, corner / corners).toArray());
    if (ring === rings) continue;
    for (let corner = 0; corner < corners; corner++) {
      const a = ring * (corners + 1) + corner;
      const b = a + corners + 1;
      index.push(a, a + 1, b, b, a + 1, b + 1);
    }
  }
  const geometry = new THREE.BufferGeometry();
  geometry.setAttribute('position', new THREE.Float32BufferAttribute(places, 3));
  geometry.setAttribute('uv', new THREE.Float32BufferAttribute(new Float32Array((places.length / 3) * 2), 2));
  geometry.setIndex(index);
  geometry.computeVertexNormals();
  return geometry;
}
