# Stage 1: build the frontend -> static files. Vite: dist (default). Next.js with
# output: "export" in next.config: set DIST_DIR=out below. Everything else stays the same.
FROM node:22-alpine AS build
WORKDIR /app
COPY package*.json ./
RUN npm ci
COPY . .
RUN npm run build

# Stage 2: tiny nginx image that only serves those files on port 8080
FROM nginx:1.27-alpine
ARG DIST_DIR=dist
ARG GIT_SHA=dev
ENV GIT_SHA=$GIT_SHA API_URL=""
# The nginx image runs envsubst on /etc/nginx/templates/*.template at start-up,
# so API_URL (set on the Cloud Run service) reaches the browser via /config.js
COPY nginx/default.conf.template /etc/nginx/templates/default.conf.template
COPY --from=build /app/${DIST_DIR} /usr/share/nginx/html
EXPOSE 8080
