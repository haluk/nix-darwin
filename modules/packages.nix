{ pkgs, lib, ... }:

let
  # Qt 6 for building Qt apps (e.g. vym) with CMake
  qtPackages = with pkgs.qt6; [ qtbase qtsvg qtdeclarative qttools ];
in
{
  # Per-machine packages; gitignored, so only imported where the file exists
  imports = lib.optional (builtins.pathExists ./local.nix) ./local.nix;

  # Tools configured in home.nix (zsh, starship, zoxide, atuin, fzf, carapace,
  # bat, direnv, eza, git, difftastic, gnupg) are installed by home-manager.
  # Project-specific tools (compilers, SDKs, databases) belong in a per-project
  # flake/direnv or `nix shell nixpkgs#<pkg>`, not here.
  environment.systemPackages = with pkgs; [
    # Shells & Terminals
    nushell
    ghostty-bin

    # Editors & Version Control
    emacs
    (hunspell.withDicts (d: [ d.en_US ])) # Doom's spell module; the wrapper sets DICPATH
    pngpaste # Doom's org +dragndrop: paste clipboard images into org files
    (plantuml.overrideAttrs { doCheck = false; }) # Doom's plantuml module; bundles its own JRE. shortcut: tests skipped, 1.2026.10 fails 6 upstream; drop once nixpkgs fixes it
    graphviz # dot: PlantUML renders most diagram types with it
    neovim
    lazygit
    lazydocker
    gitleaks

    # Doom Emacs language modules (`doom doctor` checks for these)
    pandoc # markdown preview, and org's +pandoc export
    quarto # bundles its own pandoc/deno/typst; PDF output uses the TeX Live from tex.nix
    cljfmt # clojure
    sbcl # common-lisp
    racket # racket: raco, drracket; `raco fmt` is installed by home.nix
    ocamlPackages.ocaml # ocaml: one package set so the tools match the compiler
    ocamlPackages.ocamlformat
    ocamlPackages.dune_3
    ocamlPackages.utop
    ocamlPackages.ocp-indent
    ocamlPackages.merlin

    # Development & Build Tools
    bun
    nodejs
    js-beautify # Doom's web module: formats JS/CSS/HTML
    prettier # JS/TS/JSON/CSS/Markdown/YAML formatter
    nixfmt # official Nix formatter (Prettier can't format .nix)
    stylelint # Doom's web module: lints CSS (uses the project's .stylelintrc)
    uv
    python3 # macOS ships 3.9 at /usr/bin; tmux-fzf-links needs >= 3.10
    vlang # V; `v up` can't write to the Nix store, `make update` upgrades it
    just
    cmake
    gnumake # Apple's make is 3.81 (2006); GNU make 4.x is a compatible superset
    mkcert
    editorconfig-core-c
    tree-sitter
    openssl
    watchexec
    texlab
    lua55Packages.digestif

    # Container
    colima
    docker
    docker-compose
    docker-buildx
    docker-credential-helpers
    dockfmt # Dockerfile formatter; Doom's docker module uses it

    # Search, Filtering & Navigation
    ripgrep
    fd
    jq
    jnv # interactive JSON viewer with jq filters
    yq-go
    sd
    yazi

    # System Monitoring & Info
    fastfetch
    btop
    procs
    dust
    duf

    # Files & Archives (macOS tar is bsdtar: handles zip/tar.gz/tar.xz/tar.zst)
    _7zz # 7z/rar
    unar # rar for zsh's `extract` (its 7z case uses the 7za shim in dotfiles/zsh)
    zstd
    rsync # macOS ships the limited openrsync
    coreutils-prefixed # GNU tools as gls, gdate, ...; Doom's dired uses gls
    dos2unix
    shellcheck
    shfmt
    hyperfine
    tokei

    # Media
    mpv

    # Security & Networking
    age
    sops
    moreutils
    xh
    nmap
  ] ++ qtPackages;

  # The system profile doesn't link lib/cmake, so point CMake's find_package at each Qt package
  environment.variables.CMAKE_PREFIX_PATH = lib.concatMapStringsSep ":" toString qtPackages;
}
