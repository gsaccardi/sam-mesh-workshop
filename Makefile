.DEFAULT_GOAL := help

.PHONY: help doctor install join up status demo demo-offline down preview test lint check

help: ## Show the available commands
	@./workshop help

doctor: ## Check this Mac before the workshop
	@./workshop doctor

install: ## Install SAM locally inside .workshop/bin
	@./workshop install

join: ## Enroll this workshop node using browser login
	@./workshop join

up: ## Start the local SAM node in the background
	@./workshop up

status: ## Show local node health and paths
	@./workshop status

demo: ## Run live discovery and a remote tool call
	@./workshop demo live

demo-offline: ## Rehearse the same story with deterministic output
	@./workshop demo offline

down: ## Gracefully stop the workshop node
	@./workshop down

preview: ## Re-render the animated README terminal preview (macOS)
	@./scripts/render-preview.sh assets/workshop-preview.gif

lint: ## Parse every Bash script and check repository hygiene
	@./tests/lint.sh

test: ## Run dependency-free tests
	@./tests/test.sh

check: lint test ## Run the same checks as CI
