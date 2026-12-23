# ======== 1. Turborepo Prune ステージ ========
FROM ghcr.io/user-komeda/docker_node_private:main@sha256:2c5740b2ecaf364fd56e302f77a54469bed81ed2f08bfd4dd59d7f925f401e0d AS pruner

WORKDIR /app
ENV NODE_USE_ENV_PROXY=1

COPY . .

RUN yarn dlx turbo prune --scope=backend --docker


# ======== 2. infisicalLauncher 取得ステージ ========
FROM ghcr.io/user-komeda/docker_node_private:main@sha256:2c5740b2ecaf364fd56e302f77a54469bed81ed2f08bfd4dd59d7f925f401e0d AS launcher-builder

WORKDIR /app
ENV NODE_USE_ENV_PROXY=1

RUN microdnf install -y git openssh-clients && \
    microdnf clean all && \
    mkdir -p -m 0700 ~/.ssh && \
    ssh-keyscan -H github.com >> ~/.ssh/known_hosts

COPY --from=pruner /app/out/json/ .
COPY .yarn ./.yarn
COPY .yarnrc.yml ./.yarnrc.yml

RUN --mount=type=ssh yarn install --immutable


# ======== 3. Go ビルドステージ ========
FROM golang:1.27-alpine@sha256:8a75a689dd0c842764e6df05ff6d8a06fd2c2824f3668352f747bef28e6b39fa AS go-builder

WORKDIR /app

RUN apk add --no-cache git

COPY /apps/backend/go.mod /apps/backend/go.sum ./

RUN go mod download

COPY /apps/backend/ .

RUN CGO_ENABLED=0 GOOS=linux GOARCH=amd64 go build -ldflags="-s -w" -o server .


# ======== 4. 実行ステージ ========
FROM ghcr.io/user-komeda/docker_node_private:main@sha256:2c5740b2ecaf364fd56e302f77a54469bed81ed2f08bfd4dd59d7f925f401e0d AS runner

WORKDIR /app
ENV NODE_USE_ENV_PROXY=1

COPY --from=go-builder /app/server .
COPY --from=launcher-builder /app/node_modules/infisicalLauncher/dist/index.cjs ./infisicalLauncher.cjs

USER 1001:1001

EXPOSE 8080

CMD ["node", "./infisicalLauncher.cjs", "--path=/videoStreaming/backend/", "--", "./server"]
