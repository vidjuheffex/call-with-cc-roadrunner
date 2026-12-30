.PHONY: sync dev build check
BASE_PATH ?= /
PORT ?= 4173

# Refresh from the public master ref only. Preview documents stay in Prismic.
sync:
	uv run --locked python sync.py

dev: sync
	uv run --locked roadrunner dev site.scm --port $(PORT)

build: sync
	uv run --locked roadrunner export site.scm --base-path "$(BASE_PATH)" -o dist
	uv run --locked python verify.py "$(BASE_PATH)"

check: build
	uv run --locked --with playwright python browser.py "$(BASE_PATH)"
