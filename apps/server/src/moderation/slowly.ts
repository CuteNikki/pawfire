/** For tests: what someone sends of which the end only comes with `finish`. */
export function sendSlowly(what: unknown) {
  const { readable, writable } = new TransformStream<Uint8Array, Uint8Array>();
  const writer = writable.getWriter();
  const bytes = new TextEncoder().encode(JSON.stringify(what));
  void writer.write(bytes.slice(0, 1));
  return {
    body: readable,
    finish: () => {
      void writer.write(bytes.slice(1));
      void writer.close();
    },
  };
}
