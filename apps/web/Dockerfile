# The website. Built with Bun, run on Node: Next's own standalone server, with just what it needs. Build it from the root
# of the repository, as compose.yaml does: docker build -f apps/web/Dockerfile .
FROM oven/bun:1.4.5-alpine AS build
WORKDIR /app
# Dependencies first, so a change to the code alone reuses them. The lockfile is about all packages, so it needs them all
COPY package.json bun.lock ./
COPY apps/game/package.json apps/game/
COPY apps/godot/tools/package.json apps/godot/tools/
COPY apps/server/package.json apps/server/
COPY apps/web/package.json apps/web/
COPY packages/shared/package.json packages/shared/
RUN bun install --frozen-lockfile --filter '@campfire/web'
COPY tsconfig.base.json ./
COPY apps/web apps/web
# Both are built into the pages
ARG NEXT_PUBLIC_GAME_URL
ARG NEXT_PUBLIC_SITE_URL
RUN NEXT_PUBLIC_GAME_URL="$NEXT_PUBLIC_GAME_URL" NEXT_PUBLIC_SITE_URL="$NEXT_PUBLIC_SITE_URL" bun run --cwd apps/web build

FROM node:24-alpine
WORKDIR /app
# Next listens on HOSTNAME, which Docker sets to the container's id; every address instead
ENV NODE_ENV=production PORT=3001 HOSTNAME=0.0.0.0
# Owned by node, as the server writes its cache into .next/cache
COPY --from=build --chown=node:node /app/apps/web/.next/standalone ./
COPY --from=build --chown=node:node /app/apps/web/.next/static apps/web/.next/static
COPY --from=build --chown=node:node /app/apps/web/public apps/web/public
USER node
EXPOSE 3001
CMD ["node", "apps/web/server.js"]
