import * as THREE from 'three';

/**
 * Sends the pictures on everything in `root` to the graphics card. That happens when something is seen for the first time
 * otherwise, and those on tents are large enough for the game to stutter when a player turns around to one.
 */
export function sendPictures(renderer: Pick<THREE.WebGLRenderer, 'initTexture'>, root: THREE.Object3D) {
  const pictures = new Set<THREE.Texture>();
  root.traverse((part) => {
    if (!(part instanceof THREE.Mesh)) return;
    for (const material of [part.material].flat() as THREE.Material[])
      for (const value of Object.values(material)) if (value instanceof THREE.Texture) pictures.add(value);
  });
  for (const picture of pictures) renderer.initTexture(picture);
}
