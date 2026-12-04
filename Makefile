# path:, not the git default: it sees the untracked, per-machine host.nix
FLAKE := path:$(CURDIR)
REBUILD := sudo -H darwin-rebuild # -H: root uses its own HOME, not yours

.DEFAULT_GOAL := help
.PHONY: help bootstrap switch build diff check test update upgrade tools rollback generations omniwm omniwm-check omniwm-reset pdf-tools clean gc uninstall

help: ## Show this help
	@grep -E '^[a-z-]+:.*## ' $(MAKEFILE_LIST) | awk -F ':.*## ' '{printf "  \033[1;34m%-12s\033[0m %s\n", $$1, $$2}'

bootstrap: ## Set up a fresh Mac (asks for user, hostname, optional packages)
	./bootstrap.sh

switch: omniwm-check ## Apply the configuration
	$(REBUILD) switch --flake $(FLAKE)

# Stop a switch while OmniWM has settings changed in the app that aren't in dotfiles/
# yet (a file no longer matches the hash the last switch installed). A file without a
# stamp was never installed by a switch (new machine): the switch backs it up and
# replaces it.
OMNIWM_FILES := settings.luau:omniwm-settings.luau shell/shell.luau:omniwm-shell.luau
omniwm-check:
	@for pair in $(OMNIWM_FILES); do \
		cfg=~/.config/omniwm/$${pair%%:*}; src=dotfiles/$${pair##*:}; \
		stamp=$$(dirname "$$cfg")/.$$(basename "$$cfg").sha256; \
		if [ -e "$$cfg" ] && [ -e "$$stamp" ] && ! cmp -s "$$cfg" "$$src" \
		   && [ "$$(shasum -a 256 < "$$cfg" | cut -d' ' -f1)" != "$$(cat "$$stamp")" ]; then \
			echo "OmniWM's $$cfg was changed in the app since the last switch."; \
			echo "  keep it:    make omniwm        (then review/commit $$src)"; \
			echo "  discard it: make omniwm-reset  (backs it up, then switches)"; \
			exit 1; \
		fi; \
	done

# Back up OmniWM files changed in the app, then switch so dotfiles/ replaces them
omniwm-reset: ## Drop OmniWM settings changed in the app (backed up) and switch
	@for pair in $(OMNIWM_FILES); do \
		cfg=~/.config/omniwm/$${pair%%:*}; \
		if [ -e "$$cfg" ] && ! cmp -s "$$cfg" dotfiles/$${pair##*:}; then \
			mv -v "$$cfg" "$$cfg.bak-$$(date +%Y%m%d)"; \
		fi; \
	done
	$(MAKE) switch

build: ## Build without activating (catches errors before a switch)
	darwin-rebuild build --flake $(FLAKE)

diff: build ## Show package changes the next switch would make
	nix store diff-closures /run/current-system ./result

check: ## Evaluate the flake
	nix flake check $(FLAKE)

test: ## Run Nix unit tests (prints [ ] when all pass)
	@out=$$(nix eval --impure --expr 'let lib = (builtins.getFlake "$(FLAKE)").inputs.nixpkgs.lib; in import ./tests/omniwm-shortcuts.nix { inherit lib; }'); \
	echo "$$out"; [ "$$out" = "[ ]" ]

update: ## Bump flake inputs (nixpkgs, nix-darwin, home-manager); then `make switch`
	nix flake update --flake $(FLAKE)

upgrade: ## Upgrade Determinate Nix, Homebrew casks, uv tools and tmux plugins (never automatic)
	sudo determinate-nixd upgrade
	brew update && brew upgrade
	uv tool upgrade --all
	~/.config/tmux/plugins/tpm/bin/update_plugins all

tools: ## Install uv-tools.txt and `raco fmt` (`make switch` does this too)
	grep -v -e '^#' -e '^$$' uv-tools.txt | while read -r spec; do uv tool install $$spec; done
	raco pkg install --auto --batch --user --skip-installed fmt

omniwm: ## Copy OmniWM's current settings and menu bar into dotfiles/ (to commit)
	@for pair in $(OMNIWM_FILES); do \
		cp -v ~/.config/omniwm/$${pair%%:*} dotfiles/$${pair##*:}; \
	done

# autobuild's brew step is skipped (-D): Homebrew is Nix-managed here and would pull
# in ~50 formulae. A throwaway nix dev shell supplies the tools instead; unlike
# `nix shell` it sets ACLOCAL_PATH (pkg.m4 for autoreconf) and PKG_CONFIG_PATH.
PDF_TOOLS := ~/.config/emacs/.local/straight/build-*/pdf-tools
PDF_TOOLS_SHELL := let p = import (builtins.getFlake "nixpkgs") { system = builtins.currentSystem; }; \
	in p.mkShell { packages = with p; [ poppler pkg-config autoconf automake gnumake libpng ]; }
pdf-tools: ## Build pdf-tools' epdfinfo in a nix dev shell (Doom: after `doom sync`/Emacs upgrade)
	nix develop --impure --expr '$(PDF_TOOLS_SHELL)' -c \
		sh -c 'cd $(PDF_TOOLS)/build/server && ./autobuild -D -i $(PDF_TOOLS)'

rollback: ## Switch back to the previous generation
	$(REBUILD) --rollback

generations: ## List system generations
	$(REBUILD) --list-generations

clean: ## Clear caches (Nix store garbage, Homebrew, uv); keeps generations
	nix store gc
	brew cleanup --prune=all
	uv cache clean

gc: ## Delete generations older than 7 days, then clean
	sudo nix-collect-garbage --delete-older-than 7d
	nix-collect-garbage --delete-older-than 7d
	$(MAKE) clean

uninstall: ## Remove nix-darwin and Nix itself (asks first)
	@printf 'This removes nix-darwin, home-manager links and Nix (/nix). Homebrew and its apps stay.\nType "uninstall" to continue: '; \
	read answer; [ "$$answer" = uninstall ] || { echo Aborted.; exit 1; }
	sudo darwin-uninstaller
	sudo /nix/nix-installer uninstall
