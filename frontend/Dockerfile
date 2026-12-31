# Stage 1: check the types and build the static files.
FROM node:26.15.1-alpine3.24 AS build
WORKDIR /srv
# Copied alone first: a code change does not reinstall the dependencies.
COPY package.json package-lock.json ./
RUN npm ci
COPY . .
RUN npm run build

# Stage 2: no Node in the image we publish, only nginx and the files.
FROM nginx/nginx-unprivileged:1.30.9-alpine3.24-slim
# Security fixes of Alpine that are newer than the nginx image.
USER root
RUN apk upgrade --no-cache
# At startup, the image writes conf.d/default.conf from this template and these variables.
COPY nginx.conf /etc/nginx/templates/default.conf.template
# 1: also read the address of the DNS server, for `resolver`.
ENV NGINX_ENTRYPOINT_LOCAL_RESOLVERS=1 PROMETHEUS_HOST=prometheus
COPY --from=build /srv/dist /usr/share/nginx/html
# The nginx user, as numbers so Kubernetes can check that it is not root.
USER 101:101
EXPOSE 8080
# Kubernetes ignores this and uses its own probes.
HEALTHCHECK --interval=10s --timeout=3s --start-period=5s --retries=3 \
    CMD ["wget", "-q", "-O", "/dev/null", "http://127.0.0.1:8080/"]
