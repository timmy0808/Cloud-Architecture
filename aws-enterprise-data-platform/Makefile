.PHONY: fmt validate test lint
fmt:
	terraform fmt -recursive
validate:
	cd environments/dev && terraform init -backend=false && terraform validate
test:
	python -m pytest -q
lint:
	python -m compileall src tests
