FROM node:24-bookworm-slim AS build
WORKDIR /app
COPY package.json package-lock.json ./
RUN npm ci
COPY . .
RUN npm run build

# Package-managed NGINX runtime without BusyBox or curl.
FROM cgr.dev/chainguard/nginx@sha256:87f510fa94ad0a5b217424a61b974ba09e5a5a16918681b85c726e3303720d5d
COPY nginx.conf /etc/nginx/nginx.conf
COPY default.conf /etc/nginx/livepoll.conf
COPY --from=build /app/dist/ /usr/share/nginx/html/
EXPOSE 8080
