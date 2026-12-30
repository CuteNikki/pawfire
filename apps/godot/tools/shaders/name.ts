const LIGHT =
  /^#define (DISABLE_LIGHT_(?:DIRECTIONAL|OMNI)|SHADOW_MODE\w+|USE_ADDITIVE_LIGHTING|ADDITIVE_\w+|BASE_PASS|MODE_RENDER_DEPTH|APPLY_TONEMAPPING|USE_INSTANCING)\s*$/gm;

/** Which shader that is, for whoever has to find it: the numbers that no other takes say so best, and then what it's drawn with. */
export function nameOf(text: string) {
  const own = text
    .match(/uniform MaterialUniforms[^{]*\{([\s\S]*?)\}/)?.[1]
    ?.match(/m_\w+/g)
    ?.slice(-7)
    .join(' ')
    .replaceAll('m_', '');
  return `${own ?? 'one of Godot itself'} | ${[...new Set([...text.matchAll(LIGHT)].map(([, name]) => name))].join(' ')}`;
}
