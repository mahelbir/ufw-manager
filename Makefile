VERSION=2.1.1

BUMP := $(word 2,$(MAKECMDGOALS))

dev:
	make test
	docker compose -f docker-compose.dev.yaml up -d --build --force-recreate


test:
	bash -n src/ufw-manager
	docker run --rm -v "$(CURDIR)/src:/work" -w /work \
	  koalaman/shellcheck-alpine \
	  shellcheck ufw-manager


version:
	@case "$(BUMP)" in \
	  patch|minor|major) ;; \
	  *) echo "usage: make version <patch|minor|major>"; exit 1 ;; \
	esac; \
	if [ -n "$$(git status --porcelain)" ]; then \
	  echo "working tree not clean; commit or stash first"; exit 1; \
	fi; \
	cur="$(VERSION)"; \
	major="$${cur%%.*}"; rest="$${cur#*.}"; minor="$${rest%%.*}"; patch="$${rest#*.}"; \
	case "$(BUMP)" in \
	  major) major=$$((major + 1)); minor=0; patch=0 ;; \
	  minor) minor=$$((minor + 1)); patch=0 ;; \
	  patch) patch=$$((patch + 1)) ;; \
	esac; \
	new="$$major.$$minor.$$patch"; \
	sed -i.bak "s/^VERSION=.*/VERSION=$$new/" Makefile && rm -f Makefile.bak; \
	git add Makefile; \
	git commit -m "$$new"; \
	git tag -a "v$$new" -m "$$new"; \
	echo "bumped $(VERSION) -> $$new; tagged v$$new (next: git push --follow-tags)"

patch minor major:
	@:

.PHONY: dev test version patch minor major
