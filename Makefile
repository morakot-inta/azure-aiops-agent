ENV ?= poc
# Two independent stacks, two resource groups, two state keys:
#   poc    -> terraform/         (prompt agent + MCP server + seeder + demo LAW)
#   hosted -> terraform-hosted/  (hosted agent infra: Foundry + ACR + tracing; shares the PoC's MCP server)
TF_DIR := $(if $(filter hosted,$(ENV)),terraform-hosted,terraform)
TF  := terraform -chdir=$(TF_DIR)

BACKEND := envs/$(ENV).backend.hcl
VARS    := -var-file=envs/$(ENV).tfvars

SECRETS := $(wildcard $(TF_DIR)/envs/$(ENV).secrets.tfvars)
ifneq ($(SECRETS),)
VARS += -var-file=envs/$(ENV).secrets.tfvars
endif

.PHONY: init plan apply destroy output validate fmt check-env deploy-function agent smoke

check-env:
	@test -f $(TF_DIR)/$(BACKEND) || { echo "no such environment: $(ENV)"; exit 1; }
	@test -f $(TF_DIR)/envs/$(ENV).tfvars || { echo "missing $(TF_DIR)/envs/$(ENV).tfvars"; exit 1; }

init: check-env
	$(TF) init -reconfigure -backend-config=$(BACKEND)

plan: init
	$(TF) plan $(VARS)

apply: init
	$(TF) apply $(VARS)

destroy: init
	$(TF) destroy $(VARS)

output: check-env
	$(TF) output

validate:
	$(TF) init -backend=false -upgrade=false
	$(TF) validate
	$(TF) fmt -recursive -check

fmt:
	$(TF) fmt -recursive

deploy-function:
	@test "$(ENV)" = "poc" || { echo "deploy-function applies to the poc stack only (MCP server + seeder live there)"; exit 1; }
	./scripts/deploy-function.sh $(ENV)

smoke:
	./scripts/smoke.sh

.venv/bin/python:
	python3 -m venv .venv
	.venv/bin/pip install --quiet -r agent/requirements.txt

agent: .venv/bin/python
	.venv/bin/python agent/create_agent.py
