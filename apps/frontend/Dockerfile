FROM ghcr.io/user-komeda/docker_node_private:main@sha256:2c5740b2ecaf364fd56e302f77a54469bed81ed2f08bfd4dd59d7f925f401e0d AS base

WORKDIR /app
ENV NODE_USE_ENV_PROXY=1


FROM base AS builder

COPY package.json yarn.lock turbo.json .yarnrc.yml ./
COPY .yarn ./.yarn
COPY apps/backend/package.json ./apps/backend/package.json
COPY apps/frontend/ ./apps/frontend/

RUN yarn dlx turbo prune --scope=frontend --docker


FROM base AS installer

RUN microdnf install -y git openssh-clients nmap-ncat && \
    microdnf clean all && \
    mkdir -p -m 0700 ~/.ssh && \
    echo 'github.com ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOMqqnkVzrm0SdG6UOoqKLsabgH5C9okWi0dh2l9GKJl' >> ~/.ssh/known_hosts

ARG GIT_SSH_COMMAND=ssh

COPY --from=builder /app/out/json/ .
COPY .yarn ./.yarn

RUN --mount=type=ssh,required=true \
    --mount=type=cache,id=videoStreamingService-yarn-frontend,target=/ci-yarn-cache,sharing=locked \
    YARN_ENABLE_GLOBAL_CACHE=false YARN_ENABLE_MIRROR=false \
    YARN_CACHE_FOLDER=/ci-yarn-cache yarn install --immutable

COPY --from=builder /app/out/full/ .

RUN --mount=type=secret,id=infisical_client_id,env=LOCAL_INFISICAL_CLIENT_ID,required=false \
    --mount=type=secret,id=infisical_client_secret,env=LOCAL_INFISICAL_CLIENT_SECRET,required=false \
    --mount=type=secret,id=infisical_project_id,env=LOCAL_INFISICAL_PROJECT_ID,required=false \
    yarn build


FROM base AS runner

COPY --from=installer --chmod=755 /app/apps/frontend/build/ /app/build/
COPY --from=installer --chmod=644 /app/apps/frontend/package.json /app/
COPY --link --from=installer /app/node_modules /app/node_modules/

RUN test -x /app/node_modules/.bin/react-router-serve && \
    test -f /app/build/server/index.js && \
    test -f /app/node_modules/infisicalLauncher/dist/index.cjs

RUN chmod 755 /app
USER 1001:1001

EXPOSE 3000

CMD ["node", "./node_modules/infisicalLauncher/dist/index.cjs", "--path=/videoStreaming/front/", "--", "./node_modules/.bin/react-router-serve", "./build/server/index.js"]
