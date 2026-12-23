FROM ghcr.io/user-komeda/docker_node_private:main@sha256:2c5740b2ecaf364fd56e302f77a54469bed81ed2f08bfd4dd59d7f925f401e0d AS base

WORKDIR /app
ENV NODE_USE_ENV_PROXY=1


FROM base AS builder

COPY . .

RUN yarn dlx turbo prune --scope=frontend --docker


FROM base AS installer

RUN microdnf install -y git openssh-clients && \
    microdnf clean all && \
    mkdir -p -m 0700 ~/.ssh && \
    ssh-keyscan -H github.com >> ~/.ssh/known_hosts

COPY --from=builder /app/out/json/ .
COPY .yarn ./.yarn
COPY .yarnrc.yml ./.yarnrc.yml

RUN --mount=type=ssh yarn install --immutable

COPY --from=builder /app/out/full/ .

RUN --mount=type=secret,id=infisical_client_id,env=LOCAL_INFISICAL_CLIENT_ID,required=false \
    --mount=type=secret,id=infisical_client_secret,env=LOCAL_INFISICAL_CLIENT_SECRET,required=false \
    --mount=type=secret,id=infisical_project_id,env=LOCAL_INFISICAL_PROJECT_ID,required=false \
    yarn build


FROM base AS runner

COPY --from=installer /app/apps/frontend/build/ /app/build/
COPY --from=installer /app/apps/frontend/package.json /app/
COPY --from=installer /app/node_modules /app/node_modules/

RUN test -x /app/node_modules/.bin/react-router-serve && \
    test -f /app/build/server/index.js && \
    test -f /app/node_modules/infisicalLauncher/dist/index.cjs

USER 1001:1001

EXPOSE 3000

CMD ["node", "./node_modules/infisicalLauncher/dist/index.cjs", "--path=/videoStreaming/front/", "--", "./node_modules/.bin/react-router-serve", "./build/server/index.js"]
