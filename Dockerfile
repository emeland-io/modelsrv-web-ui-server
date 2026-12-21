FROM golang:1.27@sha256:3e9fdd830830e9c6005d172aefd8a14aa1fd193c9975c6cb244b7810173f6d1a AS builder
ARG TARGETOS=linux
ARG TARGETARCH=amd64

WORKDIR /workspace
COPY go.mod go.sum ./
RUN go mod download
COPY . .
RUN CGO_ENABLED=0 GOOS=${TARGETOS} GOARCH=${TARGETARCH} go build -o modelsrv-web-ui-server ./cmd/modelsrv-web-ui-server

FROM alpine:3.25@sha256:deacde40308b959536d03736c06b3d40e090189155a25fe244ec5c606cf9dc2e AS ui
ARG UI_VERSION=v0.4.13-rc
SHELL ["/bin/ash", "-o", "pipefail", "-c"]
RUN wget -qO- "https://github.com/emeland-io/emeland-ui/releases/download/${UI_VERSION}/emeland-ui-${UI_VERSION}.tar.gz" \
    | tar -xz -C /tmp

FROM gcr.io/distroless/static:nonroot
WORKDIR /
COPY --from=builder /workspace/modelsrv-web-ui-server .
COPY --from=ui /tmp /static
USER 65532:65532

ENTRYPOINT ["/modelsrv-web-ui-server", "--static-dir", "/static"]
