import type { BunRequest } from 'bun';

/** The server, as far as it knows who has sent a request. */
export interface Asked {
  requestIP: (request: Request) => { address: string } | null;
}
export type Handler = (request: BunRequest, server: Asked) => Response | Promise<Response>;
export type Routes = Record<string, Partial<Record<'GET' | 'POST' | 'PUT' | 'DELETE', Handler>>>;

export const answer = (body: unknown, status = 200) =>
  Response.json(body, { status, headers: { 'Cache-Control': 'no-store' } });
export const goTo = (address: string) =>
  new Response(null, { status: 302, headers: { Location: address, 'Cache-Control': 'no-store' } });

/** The game goes on when something is wrong with what's behind this. */
export const safely =
  (
    handler: Handler,
    otherwise: (request: Request) => Response = () => answer({ error: 'unavailable' }, 503),
  ): Handler =>
  async (request, server) => {
    try {
      return await handler(request, server);
    } catch (error) {
      console.error(`${request.method} ${new URL(request.url).pathname}:`, error);
      return otherwise(request);
    }
  };

/** Only for the game at `origin` itself, not for other websites that someone has open. */
export const onlyFrom = (origin: string, handler: Handler) =>
  safely(async (request, server) =>
    request.headers.get('Origin') === origin ? handler(request, server) : answer({ error: 'not from here' }, 403),
  );

export function parseJson(text: string): unknown {
  try {
    return JSON.parse(text);
  } catch {
    return null;
  }
}
