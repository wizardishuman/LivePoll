FROM node:24-alpine3.24 AS dependencies
WORKDIR /app
COPY package.json package-lock.json ./
RUN npm ci --omit=dev

FROM alpine:3.24 AS runtime-files
# Install only Node's shared libraries and CA roots into a separate filesystem.
RUN mkdir -p /rootfs/etc/apk /rootfs/tmp \
    && cp -a /etc/apk/keys /etc/apk/repositories /rootfs/etc/apk/ \
    && apk --root /rootfs --initdb --no-cache --no-scripts add \
         alpine-release ca-certificates-bundle libstdc++ \
    && chmod 1777 /rootfs/tmp

FROM scratch
COPY --from=runtime-files /rootfs/ /
COPY --from=dependencies /usr/local/bin/node /usr/local/bin/node
WORKDIR /app
ENV NODE_ENV=production
COPY --from=dependencies /app/node_modules ./node_modules
COPY . .
USER 1000
EXPOSE 5000
CMD ["/usr/local/bin/node", "server.js"]
