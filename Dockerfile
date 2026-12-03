FROM golang:1.25 AS builder
ARG TARGETOS=linux
ARG TARGETARCH=amd64

WORKDIR /workspace
COPY go.mod go.sum ./
RUN go mod download
COPY . .
RUN CGO_ENABLED=0 GOOS=${TARGETOS} GOARCH=${TARGETARCH} go build -o modelsrv-web-ui-server ./cmd/modelsrv-web-ui-server

FROM alpine:3.22 AS ui
ARG UI_VERSION=v0.4.9-rc
# Supplied at build time. Empty defaults keep the GitLab host, project path,
# and token out of this file. CI passes CI_SERVER_URL and CI_JOB_TOKEN; a
# local build passes GITLAB_HOST and GITLAB_TOKEN (PRIVATE-TOKEN).
ARG GITLAB_HOST=
ARG CI_SERVER_URL=
ARG UI_PROJECT=
# Kaniko has no secret mount. These args exist only in this discarded stage,
# so the token is not part of the published image.
# hadolint ignore=DL3064
ARG GITLAB_TOKEN=
# hadolint ignore=DL3064
ARG CI_JOB_TOKEN=
SHELL ["/bin/ash", "-o", "pipefail", "-c"]
RUN set -eu; \
    host="$GITLAB_HOST"; \
    if [ -z "$host" ]; then host="$CI_SERVER_URL"; fi; \
    token="$GITLAB_TOKEN"; \
    header="PRIVATE-TOKEN"; \
    if [ -z "$token" ]; then token="$CI_JOB_TOKEN"; header="JOB-TOKEN"; fi; \
    missing=""; \
    if [ -z "$host" ]; then missing="$missing host"; fi; \
    if [ -z "$UI_PROJECT" ]; then missing="$missing UI_PROJECT"; fi; \
    if [ -z "$token" ]; then missing="$missing token"; fi; \
    if [ -n "$missing" ]; then \
        echo "UI download missing:${missing}" >&2; \
        exit 1; \
    fi; \
    project=$(printf '%s' "$UI_PROJECT" | sed 's|/|%2F|g'); \
    url="${host}/api/v4/projects/${project}/packages/generic/emeland-ui/${UI_VERSION}/emeland-ui-${UI_VERSION}.tar.gz"; \
    wget -qO /tmp/emeland-ui.tar.gz --header "${header}: ${token}" "$url"; \
    tar -xzf /tmp/emeland-ui.tar.gz -C /tmp; \
    rm /tmp/emeland-ui.tar.gz

FROM gcr.io/distroless/static:nonroot
WORKDIR /
COPY --from=builder /workspace/modelsrv-web-ui-server .
COPY --from=ui /tmp /static
USER 65532:65532

ENTRYPOINT ["/modelsrv-web-ui-server", "--static-dir", "/static"]
