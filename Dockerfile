# syntax=docker/dockerfile:1

# See https://gallery.ecr.aws/docker/library/node
# Floating tag on purpose: scheduled rebuilds pick up Node and Alpine patches.
# Bump the Node major and Alpine minor manually.
FROM public.ecr.aws/docker/library/node:24-alpine3.24

ENV NODE_ENV=production
ENV HTTP_PORT=3000

# Apply Alpine security fixes released after the base image was built,
# install FFmpeg and tzdata for time zone support,
# and remove package managers that racoder doesn't use at runtime
RUN apk upgrade --no-cache && \
  apk add --no-cache ffmpeg tzdata && \
  rm -rf /usr/local/lib/node_modules/npm /usr/local/lib/node_modules/corepack \
    /usr/local/bin/npm /usr/local/bin/npx /usr/local/bin/corepack \
    /usr/local/bin/yarn /usr/local/bin/yarnpkg /opt/yarn-v* \
    /tmp/* /var/cache/apk/*

WORKDIR /app
COPY --chown=node:node package.json .
COPY --chown=node:node ./src .
# Declared late so a new version only invalidates the last layers
ARG RACODER_VERSION=dev
ENV RACODER_VERSION=$RACODER_VERSION

EXPOSE $HTTP_PORT

USER node

HEALTHCHECK \
  CMD wget -S --spider http://localhost:${HTTP_PORT}/healthcheck || exit 1

CMD ["node", "server.js"]