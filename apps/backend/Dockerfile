# ======== 1. infisicalLauncher 取得ステージ ========
FROM ghcr.io/user-komeda/docker_node_private:main@sha256:2c5740b2ecaf364fd56e302f77a54469bed81ed2f08bfd4dd59d7f925f401e0d AS launcher-builder

WORKDIR /app
ENV NODE_USE_ENV_PROXY=1

RUN microdnf install -y git openssh-clients nmap-ncat && \
    microdnf clean all && \
    mkdir -p -m 0700 ~/.ssh && \
    echo 'github.com ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOMqqnkVzrm0SdG6UOoqKLsabgH5C9okWi0dh2l9GKJl' >> ~/.ssh/known_hosts

ARG GIT_SSH_COMMAND=ssh

COPY .ci-backend-pruned/json/ .
COPY .yarn ./.yarn

RUN --mount=type=ssh,required=true \
    --mount=type=cache,id=videoStreamingService-yarn-backend,target=/ci-yarn-cache,sharing=locked \
    YARN_ENABLE_GLOBAL_CACHE=false YARN_ENABLE_MIRROR=false \
    YARN_CACHE_FOLDER=/ci-yarn-cache yarn install --immutable


# ======== 2. Go ビルドステージ ========
FROM golang:1.27-alpine@sha256:8a75a689dd0c842764e6df05ff6d8a06fd2c2824f3668352f747bef28e6b39fa AS go-builder

WORKDIR /app

RUN apk add --no-cache git

COPY /apps/backend/go.mod /apps/backend/go.sum ./

RUN --mount=type=cache,id=videoStreamingService-go-mod,target=/go/pkg/mod,sharing=locked \
    GOMODCACHE=/go/pkg/mod go mod download

COPY /apps/backend/ .

RUN --mount=type=cache,id=videoStreamingService-go-mod,target=/go/pkg/mod,sharing=locked \
    --mount=type=cache,id=videoStreamingService-go-build-amd64,target=/root/.cache/go-build,sharing=locked \
    GOMODCACHE=/go/pkg/mod GOCACHE=/root/.cache/go-build \
    GOMAXPROCS=4 CGO_ENABLED=0 GOOS=linux GOARCH=amd64 go build -p=4 -ldflags="-s -w" -o server .


# ======== 3. 実行ステージ ========
FROM ghcr.io/user-komeda/docker_node_private:main@sha256:2c5740b2ecaf364fd56e302f77a54469bed81ed2f08bfd4dd59d7f925f401e0d AS runner

WORKDIR /app
ENV NODE_USE_ENV_PROXY=1

COPY --from=go-builder /app/server .
COPY --from=launcher-builder /app/node_modules/infisicalLauncher/dist/index.cjs ./infisicalLauncher.cjs

USER 1001:1001

EXPOSE 8080

CMD ["node", "./infisicalLauncher.cjs", "--path=/videoStreaming/backend/", "--", "./server"]
