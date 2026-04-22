PROJECT ?= shared-infra
COMPOSE_FILE ?= compose.yaml
ENV_FILE ?= .env
COMPOSE = docker compose -p $(PROJECT) --env-file $(ENV_FILE) -f $(COMPOSE_FILE)

.PHONY: init config pull ps up-core up-gis up-search up-vector-lite up-vector-milvus up-all stop down logs clean-unused-images clean-dangling-images

init:
	@test -f $(ENV_FILE) || cp .env.example $(ENV_FILE)
	@echo "Initialized $(ENV_FILE)"

config:
	@$(COMPOSE) config >/dev/null
	@echo "Compose config OK"

pull:
	@$(COMPOSE) --profile sql --profile nosql --profile cache --profile object --profile gis --profile vector-lite --profile vector-milvus --profile search pull

ps:
	@$(COMPOSE) ps

up-core:
	@$(COMPOSE) --profile sql --profile nosql --profile cache --profile object up -d

up-gis:
	@$(COMPOSE) --profile gis up -d

up-search:
	@$(COMPOSE) --profile search up -d

up-vector-lite:
	@$(COMPOSE) --profile vector-lite up -d

up-vector-milvus:
	@$(COMPOSE) --profile vector-milvus up -d

up-all:
	@$(COMPOSE) --profile sql --profile nosql --profile cache --profile object --profile gis --profile vector-lite --profile vector-milvus --profile search up -d

stop:
	@$(COMPOSE) stop

down:
	@$(COMPOSE) down

logs:
	@$(COMPOSE) logs -f --tail=200 $(svc)

clean-unused-images:
	@docker image prune -a -f

clean-dangling-images:
	@docker image prune -f
