# The game: its server, which also hands out the built client. Build it from the root of the repository, as compose.yaml
# does: docker build -f apps/server/Dockerfile .
# Not the smaller one on Alpine, as there's no LiveKit for it that could listen to the voice chat
FROM oven/bun:1.4.5-slim AS packages
WORKDIR /app
# Dependencies first, so a change to the code alone reuses them. The lockfile is about all packages, so it needs them all
COPY package.json bun.lock ./
COPY apps/game/package.json apps/game/
COPY apps/server/package.json apps/server/
COPY apps/web/package.json apps/web/
COPY packages/shared/package.json packages/shared/

FROM packages AS client
RUN bun install --frozen-lockfile --filter '@campfire/game'
COPY tsconfig.base.json ./
COPY scripts/compress.ts scripts/
COPY packages/shared packages/shared
COPY apps/game apps/game
# Where it will be opened, for the picture in link previews
ARG PUBLIC_URL
# Where its website is, with the terms and the privacy policy
ARG SITE_URL
RUN PUBLIC_URL="$PUBLIC_URL" SITE_URL="$SITE_URL" bun run --cwd apps/game build && bun scripts/compress.ts apps/game/dist

FROM packages
RUN bun install --frozen-lockfile --production --filter '@campfire/server'
COPY packages/shared packages/shared
COPY apps/server apps/server
COPY --from=client /app/apps/game/dist apps/game/dist
ENV NODE_ENV=production HOST=0.0.0.0 PORT=3002 GAME_FILES=/app/apps/game/dist
USER bun
EXPOSE 3002
CMD ["bun", "apps/server/src/index.ts"]
