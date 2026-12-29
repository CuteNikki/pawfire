# The game: its server, which also hands out the version for browsers. Build it from the root of the repository, as compose.yaml does:
# docker build -f apps/server/Dockerfile .
# Not the smaller one on Alpine, as there's no LiveKit for it that could listen to the voice chat, and no Godot
FROM oven/bun:1.4.5-slim AS packages
WORKDIR /app
# Dependencies first, so a change to the code alone reuses them. The lockfile is about all packages, so it needs them all
COPY package.json bun.lock ./
COPY apps/game/package.json apps/game/
COPY apps/godot/tools/package.json apps/godot/tools/
COPY apps/server/package.json apps/server/
COPY apps/web/package.json apps/web/
COPY packages/shared/package.json packages/shared/

# The engine, and what it makes a version for browsers of. All the templates come in one big file, of which this needs one
FROM packages AS godot
RUN apt-get update && apt-get install -y --no-install-recommends ca-certificates curl libfontconfig1 unzip
ARG GODOT=4.8
ARG GODOT_SHA512=3b56f9fe8f0ea24c9af9ed820d6f7897664aef4aa0fba5fa8cfc2ed6022782bba1a7a1ca69b940e680b0e942b3e154c651db1609c9eb9c96f31f2fad8352193b
ARG TEMPLATES_SHA512=1a9f118018565249d83751c9278940b08c1c00bf5c02951a55741a122cefed497fe7178832ec3818b3887f7adab03b0e4f07b0526080325292d2a08679f7e307
RUN set -e; \
  from="https://github.com/godotengine/godot/releases/download/$GODOT-stable"; \
  templates="/root/.local/share/godot/export_templates/$GODOT.stable"; \
  curl -fsSL -o /tmp/godot.zip "$from/Godot_v$GODOT-stable_linux.x86_64.zip"; \
  curl -fsSL -o /tmp/templates.zip "$from/Godot_v$GODOT-stable_export_templates.tpz"; \
  echo "$GODOT_SHA512  /tmp/godot.zip" | sha512sum -c -; \
  echo "$TEMPLATES_SHA512  /tmp/templates.zip" | sha512sum -c -; \
  unzip -p /tmp/godot.zip > /usr/local/bin/godot; \
  chmod +x /usr/local/bin/godot; \
  mkdir -p "$templates"; \
  unzip -j /tmp/templates.zip templates/version.txt templates/web_nothreads_release.zip -d "$templates"; \
  rm /tmp/godot.zip /tmp/templates.zip

FROM godot AS client
RUN bun install --frozen-lockfile --production --filter '@campfire/godot-tools'
COPY apps/godot apps/godot
# Where it will be opened, for the picture in link previews
ARG PUBLIC_URL
# Where its website is, with the terms and the privacy policy
ARG SITE_URL
# Which build it says it is, as there's no Git in here: BUILD="$(git rev-list --count HEAD) $(git describe --always)"
ARG BUILD
# The first start reads everything in, and may complain about what it hasn't read yet
RUN cd apps/godot && (godot --headless --path . --import > /tmp/import.log 2>&1 || (cat /tmp/import.log; exit 1)) \
  && PUBLIC_URL="$PUBLIC_URL" SITE_URL="$SITE_URL" PAWFIRE_BUILD="${BUILD:-0 0}" GODOT=godot tools/web.sh /web

FROM packages
RUN bun install --frozen-lockfile --production --filter '@campfire/server'
COPY packages/shared packages/shared
COPY apps/server apps/server
COPY --from=client /web game
ENV NODE_ENV=production HOST=0.0.0.0 PORT=3002 GAME_FILES=/app/game
USER bun
EXPOSE 3002
CMD ["bun", "apps/server/src/index.ts"]
