# MathMe: build, test, and the home portal (this Mac serving the app to the home Wi-Fi).
# `make` lists the commands.

FLUTTER ?= flutter
DART := $(dir $(shell command -v $(FLUTTER)))dart
SERVE := /usr/bin/python3 tool/serve_web.py

.DEFAULT_GOAL := help
.PHONY: help build test test-app test-server analyze gen kal site serve install uninstall start stop restart status logs deploy

help: ## List the commands
	@grep -E '^[a-z-]+:.*## ' $(MAKEFILE_LIST) | awk -F':.*## ' '{printf "  make %-12s %s\n", $$1, $$2}'

# ---- app

build: ## Build the web app into build/web
	$(FLUTTER) build web --release --no-web-resources-cdn

test: test-app test-server ## Run all tests

test-app: ## Run the app tests
	$(FLUTTER) test

test-server: ## Run the portal (sync server) tests
	/usr/bin/python3 -m unittest discover -s tool -p '*_test.py'

analyze: ## Lint the app
	$(FLUTTER) analyze

gen: ## Regenerate database code after changing lib/data/db.dart
	$(DART) run build_runner build

kal: ## Refresh chapter lists from ../kal-imbamaai
	$(DART) run tool/import_kal_index.dart ../kal-imbamaai

site: ## Refresh the project page data (docs/data.js) from the app code
	$(DART) run tool/site_data.dart

# ---- home portal

serve: ## Serve in this terminal (Ctrl+C stops)
	$(SERVE)

install: ## Serve always: starts at login (machine start) and restarts if it stops
	$(SERVE) --install

uninstall: ## Stop serving always (the progress copy is kept)
	$(SERVE) --uninstall

start: ## Start the installed portal
	$(SERVE) --start

stop: ## Stop the portal until the next login or `make start`
	$(SERVE) --stop

restart: ## Restart the portal (needed after changing tool/serve_web.py)
	$(SERVE) --restart

status: ## Is it running? Which address to open on each device
	@$(SERVE) --status

logs: ## Follow the portal log
	tail -f ~/Library/Logs/mathme-portal.log

deploy: build restart ## Build and restart: devices get the new version when they reload
