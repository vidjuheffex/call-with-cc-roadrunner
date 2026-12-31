.PHONY: dev build check
BASE_PATH ?= /
PORT ?= 4173

# Keep development reloads offline once the published revision is cached.
dev:
	PRISMIC_CACHED=1 uv run --locked roadrunner dev site.scm --port $(PORT)

build:
	PRISMIC_CACHED=0 uv run --locked roadrunner export site.scm --base-path "$(BASE_PATH)" -o dist
	uv run --locked python verify.py "$(BASE_PATH)"

check: build
	uv run --locked ocotillo test-headlines.scm
	uv run --locked ocotillo test-journal.scm
	uv run --locked python verify.py "$(BASE_PATH)" --cached
	uv run --locked python browser.py "$(BASE_PATH)"
