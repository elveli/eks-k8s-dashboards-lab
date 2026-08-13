SHELL := /bin/bash
.DEFAULT_GOAL := help

# ENV selects which env/ directory chaos-on, chaos-off, context, destroy, and
# inventory act on. up-aws/up-local always act on their own directory
# regardless of ENV. Defaults to the last value persisted by `make env
# ENV=...` (see the `env` target below), or "local" if that's never been run.
ENV_FILE := .current-env
ENV ?= $(shell cat $(ENV_FILE) 2>/dev/null || echo local)

ROOT_DIR := $(shell pwd)
SCRIPTS := $(ROOT_DIR)/scripts

.PHONY: help up-aws up-local dash-headlamp dash-skooner dash-radar token chaos-on chaos-off verify destroy pods nodes ports status context env inventory

help: ## Show this help
	@echo "Targets:"
	@grep -E '^[a-zA-Z_-]+:.*## ' $(MAKEFILE_LIST) | awk 'BEGIN {FS = ":.*## "}; {printf "  %-16s %s\n", $$1, $$2}'
	@echo ""
	@echo "ENV=aws|local selects the target for chaos-on/chaos-off/context/destroy/inventory."
	@echo "Currently: ENV=$(ENV) (persisted in $(ENV_FILE) - change with 'make env ENV=aws|local')."
	@echo "DASH=headlamp|skooner|radar is required for 'token'."

up-aws: ## Provision the AWS target (VPC + EKS + dashboards + sample apps) and point kubectl at it
	cd envs/aws && terraform init && terraform apply
	@cmd="$$(cd envs/aws && terraform output -raw kubeconfig_command)"; \
	echo "==> $$cmd"; \
	eval "$$cmd"

up-local: ## Provision the local (Docker Desktop) target after preflight checks
	$(SCRIPTS)/preflight-local.sh
	cd envs/local && terraform init && terraform apply

dash-headlamp: ## Port-forward Headlamp to localhost:8081 and print a login token
	$(SCRIPTS)/port-forward-headlamp.sh

dash-skooner: ## Port-forward Skooner to localhost:8082 and print a login token
	$(SCRIPTS)/port-forward-skooner.sh

dash-radar: ## Port-forward Radar to localhost:9280 (no token - auth.mode=none)
	$(SCRIPTS)/port-forward-radar.sh

token: ## Mint a fresh login token: make token DASH=headlamp|skooner|radar
	@if [ -z "$(DASH)" ]; then echo "Usage: make token DASH=headlamp|skooner|radar"; exit 1; fi
	$(SCRIPTS)/token.sh $(DASH)

chaos-on: ## Enable the demo-broken namespace on ENV (default: local)
	cd envs/$(ENV) && terraform apply -var enable_chaos_workloads=true

chaos-off: ## Disable (destroy) the demo-broken namespace on ENV (default: local)
	cd envs/$(ENV) && terraform apply -var enable_chaos_workloads=false

verify: ## terraform validate + tflint on both envs, plus a dashboard/workload readiness check
	$(SCRIPTS)/verify.sh

status: ## Live overview: nodes, pods in every lab namespace, HPA state
	$(SCRIPTS)/status.sh

env: ## Show the active ENV, or switch it: make env ENV=aws|local (persists for chaos-on/chaos-off/context/destroy/inventory)
	@echo "$(ENV)" > $(ENV_FILE)
	@echo "Active env: $(ENV)"

inventory: ## List this lab's AWS resources by tag (NAT/EIP/EBS/LB/VPC) - confirms make destroy left nothing billable
	@AWS_REGION=$${AWS_REGION:-us-west-2} $(SCRIPTS)/inventory.sh

context: ## Switch kubectl's current context to ENV's cluster (default: local)
	@if [ "$(ENV)" = "aws" ]; then \
		kubectl config use-context dashlab || { echo "No 'dashlab' context - run 'make up-aws' first."; exit 1; }; \
	else \
		kubectl config use-context docker-desktop || { echo "No 'docker-desktop' context - is Docker Desktop's Kubernetes enabled?"; exit 1; }; \
	fi
	@echo "Current context: $$(kubectl config current-context)"

pods: ## Pods in the lab's namespaces only (headlamp/skooner/radar/demo/demo-broken/demo-batch)
	@kubectl get pods -A | { read -r header; echo "$$header"; grep -E '^(headlamp|skooner|radar|demo|demo-broken|demo-batch)[[:space:]]'; } || true

nodes: ## Cluster nodes (kubectl get nodes -o wide)
	kubectl get nodes -o wide

ports: ## Local port map for the three dashboards, plus any port-forwards currently running
	@echo "Headlamp  http://localhost:8081  (make dash-headlamp)"
	@echo "Skooner   http://localhost:8082  (make dash-skooner)"
	@echo "Radar     http://localhost:9280  (make dash-radar)"
	@echo ""
	@echo "Currently running:"
	@ps aux | grep '[k]ubectl.*port-forward' || echo "  (none)"

destroy: ## Tear down ENV (default: local). Use ENV=aws to remove all billable AWS resources.
	cd envs/$(ENV) && terraform destroy
