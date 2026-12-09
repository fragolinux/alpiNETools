# syntax=docker/dockerfile:1.6
ARG GO_BUILDER_IMAGE=dhi.io/golang:1-alpine3.24-dev@sha256:4704447ec7de0d76a2fab4bc8075a08cd93032a1ce20316399bbca74f1b1bce3
ARG FINAL_BASE_IMAGE=dhi.io/alpine-base:3.24-alpine3.24-dev@sha256:e8ea5cd1031f302d73920e38c0c9ff4090368f5ddbbfae519de9ea24865464bd
ARG GO_VERSION=1.27.4

########################################
# GO BUILDER STAGE (Cato CA for local builds)
########################################
FROM ${GO_BUILDER_IMAGE} AS gobuilder

ARG GO_VERSION
ARG DSTP_VERSION=0.4.23
ARG DSTP_XNET_VERSION=v0.63.0
ARG K9S_VERSION=v0.51.0
ARG KUBECTL_SRC_VERSION=v1.36.7
ARG YQ_VERSION=v4.54.3
ARG TARGETARCH

RUN apk add --no-cache --upgrade git ca-certificates tar && \
    update-ca-certificates

# Force a patched Go toolchain so Trivy doesn't flag Go stdlib CVEs in built binaries.
ENV PATH="/usr/local/go/bin:${PATH}"
RUN arch="${TARGETARCH:-amd64}" && \
    wget -q "https://go.dev/dl/go${GO_VERSION}.linux-${arch}.tar.gz" -O /tmp/go.tgz && \
    rm -rf /usr/local/go && \
    tar -C /usr/local -xzf /tmp/go.tgz && \
    rm -f /tmp/go.tgz && \
    go version

ENV CGO_ENABLED=0
RUN --mount=type=cache,target=/go/pkg/mod \
    --mount=type=cache,target=/root/.cache/go-build \
    git -c advice.detachedHead=false clone --depth 1 --branch v${DSTP_VERSION} https://github.com/ycd/dstp.git /src/dstp && \
    cd /src/dstp && \
    go mod edit -require=golang.org/x/net@${DSTP_XNET_VERSION} && \
    go mod edit -replace=golang.org/x/net=golang.org/x/net@${DSTP_XNET_VERSION} && \
    go mod tidy && \
    GOBIN=/out GOOS=linux GOARCH="${TARGETARCH}" go install -ldflags "-s -w" ./cmd/dstp

RUN --mount=type=cache,target=/go/pkg/mod \
    --mount=type=cache,target=/root/.cache/go-build \
    git -c advice.detachedHead=false clone --depth 1 --branch ${K9S_VERSION} https://github.com/derailed/k9s.git /src/k9s && \
    cd /src/k9s && \
    GOPROXY=https://proxy.golang.org,direct go mod edit -require=github.com/klauspost/compress@v1.20.5 && \
    GOPROXY=https://proxy.golang.org,direct go mod edit -replace=github.com/klauspost/compress=github.com/klauspost/compress@v1.20.5 && \
    GOPROXY=https://proxy.golang.org,direct go mod edit -require=oras.land/oras-go/v2@v2.7.0 && \
    GOPROXY=https://proxy.golang.org,direct go mod edit -replace=oras.land/oras-go/v2=oras.land/oras-go/v2@v2.7.0 && \
    GOPROXY=https://proxy.golang.org,direct go mod edit -replace=github.com/aws/aws-sdk-go-v2/service/s3=github.com/aws/aws-sdk-go-v2/service/s3@v1.117.1 && \
    GOPROXY=https://proxy.golang.org,direct go mod edit -replace=go.opentelemetry.io/otel=go.opentelemetry.io/otel@v1.47.0 && \
    GOPROXY=https://proxy.golang.org,direct go mod edit -replace=go.opentelemetry.io/otel/sdk=go.opentelemetry.io/otel/sdk@v1.47.0 && \
    GOPROXY=https://proxy.golang.org,direct go mod edit -require=go.opentelemetry.io/otel/trace@v1.47.0 && \
    GOPROXY=https://proxy.golang.org,direct go mod edit -replace=go.opentelemetry.io/otel/trace=go.opentelemetry.io/otel/trace@v1.47.0 && \
    GOPROXY=https://proxy.golang.org,direct go mod edit -require=github.com/moby/sys/user@v0.5.1 && \
    GOPROXY=https://proxy.golang.org,direct go mod edit -replace=github.com/moby/sys/user=github.com/moby/sys/user@v0.5.1 && \
    GOPROXY=https://proxy.golang.org,direct go mod edit -require=github.com/andybalholm/brotli@v1.3.0 && \
    GOPROXY=https://proxy.golang.org,direct go mod edit -replace=github.com/andybalholm/brotli=github.com/andybalholm/brotli@v1.3.0 && \
    GOPROXY=https://proxy.golang.org,direct go mod edit -require=github.com/hashicorp/go-getter@v1.8.10 && \
    GOPROXY=https://proxy.golang.org,direct go mod edit -replace=github.com/hashicorp/go-getter=github.com/hashicorp/go-getter@v1.8.10 && \
    GOPROXY=https://proxy.golang.org,direct go mod edit -require=github.com/go-jose/go-jose/v4@v4.1.9 && \
    GOPROXY=https://proxy.golang.org,direct go mod edit -replace=github.com/go-jose/go-jose/v4=github.com/go-jose/go-jose/v4@v4.1.9 && \
    GOPROXY=https://proxy.golang.org,direct go mod edit -require=github.com/go-git/go-git/v5@v5.19.3 && \
    GOPROXY=https://proxy.golang.org,direct go mod edit -require=github.com/aws/aws-sdk-go-v2/service/s3@v1.117.1 && \
    GOPROXY=https://proxy.golang.org,direct go mod edit -require=go.opentelemetry.io/otel@v1.47.0 && \
    GOPROXY=https://proxy.golang.org,direct go mod edit -require=go.opentelemetry.io/otel/sdk@v1.47.0 && \
    GOPROXY=https://proxy.golang.org,direct go mod edit -require=golang.org/x/crypto@v0.59.0 && \
    GOPROXY=https://proxy.golang.org,direct go mod edit -require=golang.org/x/mod@v0.43.0 && \
    GOPROXY=https://proxy.golang.org,direct go mod edit -require=golang.org/x/net@${DSTP_XNET_VERSION} && \
    GOPROXY=https://proxy.golang.org,direct go mod edit -require=golang.org/x/text@v0.44.0 && \
    GOPROXY=https://proxy.golang.org,direct go mod edit -require=google.golang.org/grpc@v1.85.0 && \
    GOPROXY=https://proxy.golang.org,direct go mod edit -replace=golang.org/x/crypto=golang.org/x/crypto@v0.59.0 && \
    GOPROXY=https://proxy.golang.org,direct go mod edit -replace=golang.org/x/mod=golang.org/x/mod@v0.43.0 && \
    GOPROXY=https://proxy.golang.org,direct go mod edit -replace=golang.org/x/net=golang.org/x/net@${DSTP_XNET_VERSION} && \
    GOPROXY=https://proxy.golang.org,direct go mod edit -replace=golang.org/x/text=golang.org/x/text@v0.44.0 && \
    GOPROXY=https://proxy.golang.org,direct go mod edit -replace=google.golang.org/grpc=google.golang.org/grpc@v1.85.0 && \
    go mod edit -replace=github.com/containerd/containerd=github.com/containerd/containerd@v1.7.36 && \
    go mod edit -replace=github.com/containerd/containerd/v2=github.com/containerd/containerd/v2@v2.2.10 && \
    GOPROXY=https://proxy.golang.org,direct go mod tidy && \
    BUILD_DATE=$(date -u +%Y-%m-%dT%H:%M:%SZ) && \
    GOBIN=/out GOOS=linux GOARCH="${TARGETARCH}" GOPROXY=https://proxy.golang.org,direct go install -ldflags "-s -w -X github.com/derailed/k9s/cmd.version=${K9S_VERSION} -X github.com/derailed/k9s/cmd.commit=${K9S_VERSION} -X github.com/derailed/k9s/cmd.date=${BUILD_DATE}"

RUN --mount=type=cache,target=/go/pkg/mod \
    --mount=type=cache,target=/root/.cache/go-build \
    git -c advice.detachedHead=false clone --depth 1 --branch ${KUBECTL_SRC_VERSION} https://github.com/kubernetes/kubernetes.git /src/kubernetes && \
    cd /src/kubernetes && \
    GOWORK=off GOFLAGS=-mod=mod go mod edit -require=golang.org/x/net@${DSTP_XNET_VERSION} && \
    GOWORK=off GOFLAGS=-mod=mod go mod edit -replace=golang.org/x/net=golang.org/x/net@${DSTP_XNET_VERSION} && \
    GOWORK=off GOFLAGS=-mod=mod go mod edit -require=golang.org/x/text@v0.44.0 && \
    GOWORK=off GOFLAGS=-mod=mod go mod edit -replace=golang.org/x/text=golang.org/x/text@v0.44.0 && \
    GOWORK=off GOFLAGS=-mod=mod go mod edit -require=go.opentelemetry.io/otel/trace@v1.47.0 && \
    GOWORK=off GOFLAGS=-mod=mod go mod edit -replace=go.opentelemetry.io/otel/trace=go.opentelemetry.io/otel/trace@v1.47.0 && \
    GOWORK=off GOFLAGS=-mod=mod go mod tidy && \
    KUBE_GIT_MAJOR="$(echo "${KUBECTL_SRC_VERSION#v}" | cut -d. -f1)" && \
    KUBE_GIT_MINOR="$(echo "${KUBECTL_SRC_VERSION#v}" | cut -d. -f2)" && \
    KUBE_GIT_COMMIT="$(git rev-parse --verify HEAD)" && \
    KUBE_BUILD_DATE="$(date -u +%Y-%m-%dT%H:%M:%SZ)" && \
    KUBE_LDFLAGS="-s -w -X k8s.io/component-base/version.gitMajor=${KUBE_GIT_MAJOR} -X k8s.io/component-base/version.gitMinor=${KUBE_GIT_MINOR} -X k8s.io/component-base/version.gitVersion=${KUBECTL_SRC_VERSION} -X k8s.io/component-base/version.gitCommit=${KUBE_GIT_COMMIT} -X k8s.io/component-base/version.gitTreeState=clean -X k8s.io/component-base/version.buildDate=${KUBE_BUILD_DATE}" && \
    GOWORK=off GOBIN=/out GOOS=linux GOARCH="${TARGETARCH}" GOFLAGS=-mod=mod go build -trimpath -ldflags "${KUBE_LDFLAGS}" -o /out/kubectl ./cmd/kubectl

RUN --mount=type=cache,target=/go/pkg/mod \
    --mount=type=cache,target=/root/.cache/go-build \
    git -c advice.detachedHead=false clone --depth 1 --branch ${YQ_VERSION} https://github.com/mikefarah/yq.git /src/yq && \
    cd /src/yq && \
    go mod edit -require=golang.org/x/net@${DSTP_XNET_VERSION} && \
    go mod edit -replace=golang.org/x/net=golang.org/x/net@${DSTP_XNET_VERSION} && \
    go mod tidy && \
    GOBIN=/out GOOS=linux GOARCH="${TARGETARCH}" go install -ldflags "-s -w" .

########################################
# FINAL IMAGE
########################################
FROM ${FINAL_BASE_IMAGE}

ARG TARGETARCH

RUN printf '%s\n' \
      'https://dl-cdn.alpinelinux.org/alpine/v3.24/main' \
      'https://dl-cdn.alpinelinux.org/alpine/v3.24/community' \
      > /etc/apk/repositories && \
    apk update && \
    apk upgrade --available --no-cache && \
    apk add --no-cache --upgrade \
    brotli-libs \
    expat=2.11.0-r0 \
    krb5-libs=1.22.3-r0 \
    busybox=1.37.0-r32 \
    busybox-binsh=1.37.0-r32 \
    ssl_client=1.37.0-r32 \
    libcrypto3=3.5.10-r0 \
    libssl3=3.5.10-r0 \
    musl \
    bind-tools \
    bind-libs \
    libpcap \
    python3=3.14.11-r0 \
    sqlite-libs=3.54.1-r0 \
    jq \
    gzip \
    libcap \
    libssh2 \
    libxml2=2.13.9-r5 \
    nghttp2-libs \
    c-ares \
    curl=8.23.0-r0 \
    libcurl=8.23.0-r0 \
    libexpat=2.11.0-r0 \
    zlib \
    && apk add --no-cache \
    bash \
    ca-certificates \
    iperf3 \
    tcpdump \
    net-tools \
    iproute2 \
    iputils \
    socat \
    netcat-openbsd \
    busybox-extras=1.37.0-r32 \
    jq \
    tar \
    gzip \
    bzip2 \
    openssl=3.5.10-r0 \
    file \
    nmap \
    nano \
        bash-completion && \
        apk add --no-cache \
            --repository https://dl-cdn.alpinelinux.org/alpine/v3.24/community \
            httpie mtr traceroute trurl && \
        # Fixed versions not yet in v3.24: take them from edge (same python3 3.14 ABI).
        apk add --no-cache \
            --repository https://dl-cdn.alpinelinux.org/alpine/edge/main \
            --repository https://dl-cdn.alpinelinux.org/alpine/edge/community \
            py3-urllib3=2.8.0-r0 py3-setuptools=84.0.0-r0 py3-multidict=7.2.1-r0 py3-pip=26.2.1-r1

# If you ever need sudo inside the container, re-add:
#   apk add --no-cache sudo

RUN apk add --no-cache \
    --repository http://dl-cdn.alpinelinux.org/alpine/edge/testing/ \
    hurl

COPY --from=gobuilder /out/dstp /usr/local/bin/dstp
COPY --from=gobuilder /out/k9s /usr/local/bin/k9s
COPY --from=gobuilder /out/kubectl /usr/local/bin/kubectl
COPY --from=gobuilder /out/yq /usr/local/bin/yq

# Create non-root user
RUN addgroup -S devuser && adduser -S devuser -G devuser
#
# If sudo is re-enabled, allow devuser to use sudo without password:
# RUN echo "devuser ALL=(ALL) NOPASSWD:ALL" > /etc/sudoers.d/devuser && \
#   chmod 0440 /etc/sudoers.d/devuser
#
# Enable bash completion for devuser
RUN printf '%s\n' \
  '[ -f /usr/share/bash-completion/bash_completion ] && . /usr/share/bash-completion/bash_completion' \
  > /home/devuser/.bashrc && \
  chown devuser:devuser /home/devuser/.bashrc

USER devuser
WORKDIR /home/devuser
ENV LANG=C.UTF-8

ENTRYPOINT ["bash"]
