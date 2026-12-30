# OS 判定
ifeq ($(OS),Windows_NT)
    BIN_DIR := .bin
    BIN_EXT := .exe
    RM := powershell -NoProfile -Command "Remove-Item -Force -Recurse -ErrorAction SilentlyContinue"
    MKDIR := powershell -NoProfile -Command "New-Item -ItemType Directory -Force -Path $(BIN_DIR)"
    DEV_NULL := NUL
else
    SHELL := /bin/sh
    BIN_DIR := .bin
    BIN_EXT :=
    RM := rm -rf
    MKDIR := mkdir -p $(BIN_DIR)
    DEV_NULL := /dev/null
    HOST_PLATFORM := $(shell uname -s)-$(shell uname -m)
endif

BETTERLEAKS := $(BIN_DIR)/betterleaks$(BIN_EXT)
BETTERLEAKS_VERSION := 1.8.1

INFISICAL_LAUNCHER := node ./node_modules/infisicalLauncher/dist/index.cjs
INFISICAL_COMPOSE := $(INFISICAL_LAUNCHER) --path=/videoStreaming/container/local -- docker compose -f docker-compose.yml

.PHONY: prepare-betterleaks install-betterleaks secret-check secret-check-staged clean-betterleaks \
        check-docker check-infisical prepare-compose \
        compose-up compose-up-all compose-build compose-healthcheck ci-run \
        compose-down compose-down-v

# ---- Betterleaks (Secret Check) ----
prepare-betterleaks:
ifeq ($(OS),Windows_NT)
	@if not exist "$(BETTERLEAKS)" $(MAKE) install-betterleaks
else
	@if [ ! -f "$(BETTERLEAKS)" ]; then $(MAKE) install-betterleaks; fi
endif

install-betterleaks:
ifeq ($(OS),Windows_NT)
	@echo "Installing Betterleaks v$(BETTERLEAKS_VERSION) on Windows..."
	$(MKDIR)
	powershell -NoProfile -Command "\
		$$url = 'https://github.com/betterleaks/betterleaks/releases/download/v$(BETTERLEAKS_VERSION)/betterleaks_$(BETTERLEAKS_VERSION)_windows_x64.zip'; \
		$$zip = '$(BIN_DIR)/betterleaks.zip'; \
		Invoke-WebRequest -Uri $$url -OutFile $$zip; \
		Expand-Archive -Path $$zip -DestinationPath '$(BIN_DIR)' -Force; \
		Remove-Item $$zip -Force"
else
	@echo "Installing Betterleaks v$(BETTERLEAKS_VERSION) on Unix..."
	$(MKDIR)
	@OS_NAME=$$(uname -s | tr '[:upper:]' '[:lower:]'); \
	ARCH=$$(uname -m); \
	if [ "$$ARCH" = "x86_64" ]; then ARCH="x64"; elif [ "$$ARCH" = "aarch64" ] || [ "$$ARCH" = "arm64" ]; then ARCH="arm64"; fi; \
	URL="https://github.com/betterleaks/betterleaks/releases/download/v$(BETTERLEAKS_VERSION)/betterleaks_$(BETTERLEAKS_VERSION)_$${OS_NAME}_$${ARCH}.tar.gz"; \
	curl -sSfL "$$URL" | tar -xz -C $(BIN_DIR) betterleaks
	@chmod +x $(BETTERLEAKS)
endif

secret-check: prepare-betterleaks
	$(BETTERLEAKS) git -v .

secret-check-staged: prepare-betterleaks
	$(BETTERLEAKS) git --staged -v .

clean-betterleaks:
	$(RM) "$(BIN_DIR)"

# ---- Docker / Infisical Checks ----
check-docker:
	@docker --version > $(DEV_NULL) 2>&1 || (echo "Error: docker CLI is not installed." && exit 1)
	@docker compose version > $(DEV_NULL) 2>&1 || (echo "Error: docker compose is not available." && exit 1)
	@docker info > $(DEV_NULL) 2>&1 || (echo "Error: Docker daemon is not running." && exit 1)

check-infisical:
ifeq ($(OS),Windows_NT)
	@if not exist "node_modules\infisicalLauncher\dist\index.cjs" ( \
		echo "infisicalLauncher not found. Running yarn..." && yarn --immutable \
	)
else
	@if [ ! -f "node_modules/infisicalLauncher/dist/index.cjs" ]; then \
		echo "infisicalLauncher not found. Running yarn..." && yarn --immutable; \
	fi
endif

prepare-compose: check-docker check-infisical

# ---- Docker Compose Targets ----
compose-up: prepare-compose
	$(INFISICAL_COMPOSE) up -d --wait db redis minio
	$(INFISICAL_COMPOSE) run --rm minio-init
	$(INFISICAL_COMPOSE) run --rm migration

compose-up-all: compose-build
	$(INFISICAL_COMPOSE) --profile frontend --profile backend up -d --no-build

compose-build: prepare-compose
	$(RM) ".ci-backend-pruned"
	yarn prune:backend
	@$(INFISICAL_LAUNCHER) --path=/ci/ghcr -- node -e "const {GHCR_USERNAME:u,GHCR_TOKEN:t,...env}=process.env;if(!u||!t)process.exit(2);process.exit(require('node:child_process').spawnSync('docker',['login','ghcr.io','--username',u,'--password-stdin'],{input:t,stdio:['pipe','inherit','inherit'],env}).status??1)"
	$(INFISICAL_LAUNCHER) --path=/videoStreaming/container/local -- docker buildx bake --allow=ssh -f docker-compose.yml frontend backend --progress plain --set "*.output=type=image,push=false,store=true,compression=uncompressed,force-compression=false"

compose-healthcheck: prepare-compose
	$(INFISICAL_COMPOSE) --profile frontend --profile backend up -d --wait --no-build

ci-run: export COMPOSE_PROJECT_NAME := local-ci
ifeq ($(HOST_PLATFORM),Linux-x86_64)
ci-run: export BACKEND_COMMAND := ./.ci-backend
endif
ci-run:
	yarn install --immutable
	$(MAKE) compose-build
ifeq ($(HOST_PLATFORM),Linux-x86_64)
	@set -eu; \
	  image=$$($(INFISICAL_COMPOSE) --profile backend config --format json | node -p "JSON.parse(require('node:fs').readFileSync(0,'utf8')).services.backend.image"); \
	  id=$$(docker create --entrypoint /bin/true "$$image"); \
	  tmp=apps/backend/.ci-backend.tmp; \
	  trap 'docker rm -f "$$id" >/dev/null 2>&1 || true; rm -f "$$tmp"' EXIT; \
	  docker cp "$$id:/app/server" "$$tmp"; chmod 755 "$$tmp"; go version -m "$$tmp"; \
	  mv -f "$$tmp" apps/backend/.ci-backend; docker rm "$$id" >/dev/null; trap - EXIT
endif
	@node -e "const t=JSON.parse(require('node:child_process').execSync('yarn turbo run backend#test frontend#test frontend#test:e2e frontend#lighthouse //#compose:healthcheck --dry=json',{encoding:'utf8',maxBuffer:16*1024*1024})).tasks;const ids=['backend#test','frontend#test','frontend#test:e2e','frontend#lighthouse','//#compose:healthcheck'];process.exit(ids.every(id=>t.some(x=>x.taskId===id&&x.cache?.status==='HIT'&&x.cache?.local===true))?0:1)" || $(MAKE) compose-up
	yarn check
	yarn turbo run //#compose:healthcheck

compose-down: check-docker
	$(INFISICAL_COMPOSE) --profile frontend --profile backend down

compose-down-v: check-docker
	$(INFISICAL_COMPOSE) --profile frontend --profile backend down -v
