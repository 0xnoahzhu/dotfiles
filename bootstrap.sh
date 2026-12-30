#!/usr/bin/env bash
# ==============================================================================
# Dotfiles Unified Bootstrap Script
# ==============================================================================
# Sets up symlinks, Homebrew packages (Brewfile), Neovim 0.13+ zero-Mason
# LSP/formatter toolchain, and portable Rex macOS preferences.
#
# Usage:
#   ./bootstrap.sh                   # run all steps (--link --brew --nvim --rex)
#   ./bootstrap.sh --link            # symlink ~/.config and ~/.zshrc only
#   ./bootstrap.sh --brew            # install Brewfile packages only
#   ./bootstrap.sh --nvim            # install Node/Rust LSPs & verify 24 tools
#   ./bootstrap.sh --rex             # apply portable Rex macOS defaults only
#   ./bootstrap.sh --check           # read-only toolchain & symlink audit
#   ./bootstrap.sh --dry-run [--all] # preview commands without making changes
# ==============================================================================

set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BREWFILE="$REPO_DIR/Brewfile"
REX_SCRIPT="$REPO_DIR/.config/rex/bootstrap-macos.sh"

DO_LINK=0
DO_BREW=0
DO_NVIM=0
DO_REX=0
DO_CHECK=0
DRY_RUN=0
FORCE=0
ANY_STEP=0

# Node-based LSP servers & formatters matching `.config/nvim/lua/core/tools.lua`
NPM_PACKAGES=(
  "@vtsls/language-server"
  "vscode-langservers-extracted"
  "@tailwindcss/language-server"
  "pyright"
  "bash-language-server"
  "dockerfile-language-server-nodejs"
  "@microsoft/compose-language-service"
  "@fsouza/prettierd"
)

# All 24 binaries expected by Neovim `:Tools` (`.config/nvim/lua/core/tools.lua`)
EXPECTED_NVIM_BINS=(
  "vtsls"
  "vscode-eslint-language-server"
  "vscode-html-language-server"
  "vscode-css-language-server"
  "tailwindcss-language-server"
  "gopls"
  "rust-analyzer"
  "pyright-langserver"
  "ruff"
  "lua-language-server"
  "vscode-json-language-server"
  "marksman"
  "bash-language-server"
  "docker-langserver"
  "docker-compose-langserver"
  "buf"
  "prettierd"
  "stylua"
  "gofumpt"
  "rustfmt"
  "shfmt"
  "rg"
  "fd"
  "tree-sitter"
)

usage() {
  cat <<'EOF'
Usage: ./bootstrap.sh [STEPS] [OPTIONS]

Steps (defaults to --all when no step is specified):
  --all       Run --link, --brew, --nvim, and --rex (macOS)
  --link      Symlink ~/.config and ~/.zshrc to this repository
  --brew      Install CLI tools and native LSPs/formatters from Brewfile
  --nvim      Install npm LSPs/formatters, Rust components, and verify `:Tools`
  --rex       Apply portable Rex preferences via .config/rex/bootstrap-macos.sh
  --check     Read-only audit of symlinks, fonts, and all 24 Neovim tools

Options:
  --dry-run   Print commands without modifying files, packages, or defaults
  --force     Back up and replace conflicting symlinks; forward --force to Rex
  -h, --help  Show this help message
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --all)     DO_LINK=1; DO_BREW=1; DO_NVIM=1; DO_REX=1; ANY_STEP=1; shift ;;
    --link)    DO_LINK=1; ANY_STEP=1; shift ;;
    --brew)    DO_BREW=1; ANY_STEP=1; shift ;;
    --nvim)    DO_NVIM=1; ANY_STEP=1; shift ;;
    --rex)     DO_REX=1; ANY_STEP=1; shift ;;
    --check)   DO_CHECK=1; ANY_STEP=1; shift ;;
    --dry-run) DRY_RUN=1; shift ;;
    --force)   FORCE=1; shift ;;
    -h|--help) usage; exit 0 ;;
    *)
      echo "Unknown option: $1" >&2
      usage >&2
      exit 2
      ;;
  esac
done

if [[ "$ANY_STEP" -eq 0 ]]; then
  DO_LINK=1
  DO_BREW=1
  DO_NVIM=1
  DO_REX=1
fi

run_cmd() {
  if [[ "$DRY_RUN" -eq 1 ]]; then
    printf '[dry-run]'
    for arg in "$@"; do
      printf ' %q' "$arg"
    done
    printf '\n'
  else
    "$@"
  fi
}

section() {
  printf '\n==> %s\n' "$1"
}

link_one() {
  local src="$1"
  local dst="$2"

  if [[ -L "$dst" ]]; then
    local cur
    cur="$(readlink "$dst")"
    if [[ "$cur" == "$src" ]]; then
      echo "OK: $dst -> $src (already linked)"
      return 0
    fi
  fi

  if [[ -e "$dst" || -L "$dst" ]]; then
    if [[ "$FORCE" -eq 1 ]]; then
      local backup="${dst}.bak.$(date +%Y%m%d%H%M%S)"
      echo "Backing up existing $dst -> $backup"
      run_cmd mv "$dst" "$backup"
    else
      echo "Skip: $dst already exists (re-run with --force to back up and replace)." >&2
      return 0
    fi
  fi

  run_cmd ln -s "$src" "$dst"
  echo "Linked: $dst -> $src"
}

step_link() {
  section "Linking dotfiles"
  link_one "$REPO_DIR/.config" "$HOME/.config"
  link_one "$REPO_DIR/.zshrc" "$HOME/.zshrc"
}

step_brew() {
  section "Installing Homebrew packages (Brewfile)"
  if ! command -v brew >/dev/null 2>&1; then
    echo "Error: Homebrew not found. Install from https://brew.sh first." >&2
    return 1
  fi
  run_cmd brew bundle --file="$BREWFILE"
}

check_nvim_tools() {
  local ok=0
  local total="${#EXPECTED_NVIM_BINS[@]}"
  local missing=()

  for bin in "${EXPECTED_NVIM_BINS[@]}"; do
    if command -v "$bin" >/dev/null 2>&1; then
      ok=$((ok + 1))
      printf '  [ok] %s (%s)\n' "$bin" "$(command -v "$bin")"
    else
      missing+=("$bin")
      printf '  [!!] %s (missing)\n' "$bin"
    fi
  done

  echo "Neovim toolchain status: ${ok}/${total} ready"
  if [[ "${#missing[@]}" -gt 0 ]]; then
    echo "Missing: ${missing[*]}"
  fi
}

step_nvim() {
  section "Installing Neovim LSP & formatter toolchain"

  if command -v npm >/dev/null 2>&1; then
    echo "Installing Node-based LSP servers & prettierd via npm..."
    run_cmd npm install -g "${NPM_PACKAGES[@]}"
  else
    echo "Warning: npm not found; skipping Node-based LSPs (${NPM_PACKAGES[*]})." >&2
    echo "Install Node.js (e.g. via nvm or brew install node) and re-run ./bootstrap.sh --nvim" >&2
  fi

  if command -v rustup >/dev/null 2>&1; then
    echo "Installing rust-analyzer and rustfmt via rustup..."
    run_cmd rustup component add rust-analyzer rustfmt
  else
    echo "Note: rustup not found; skipping rust-analyzer and rustfmt."
  fi

  if [[ "$DRY_RUN" -eq 0 ]]; then
    if command -v nvim >/dev/null 2>&1 && [[ -f "$HOME/.config/nvim/init.lua" ]]; then
      echo "Bootstrapping Neovim vim.pack plugins (headless)..."
      nvim --headless "+qa" || true
    fi
    echo ""
    check_nvim_tools
  fi
}

step_rex() {
  section "Applying Rex macOS preferences"
  if [[ "$(uname -s)" != "Darwin" ]]; then
    echo "Skipping Rex macOS preferences (not running on macOS)."
    return 0
  fi
  local args=()
  [[ "$DRY_RUN" -eq 1 ]] && args+=("--dry-run")
  [[ "$FORCE" -eq 1 ]] && args+=("--force")
  "$REX_SCRIPT" ${args[@]+"${args[@]}"}
}

step_check() {
  section "Dotfiles & Toolchain Audit"

  for pair in "$REPO_DIR/.config:$HOME/.config" "$REPO_DIR/.zshrc:$HOME/.zshrc"; do
    local src="${pair%%:*}"
    local dst="${pair#*:}"
    if [[ -L "$dst" && "$(readlink "$dst")" == "$src" ]]; then
      echo "  [ok] symlink $dst -> $src"
    else
      echo "  [!!] symlink $dst (expected -> $src)"
    fi
  done

  if [[ "$(uname -s)" == "Darwin" ]]; then
    if compgen -G "$HOME/Library/Fonts/BerkeleyMono*" >/dev/null 2>&1 \
       || compgen -G "/Library/Fonts/BerkeleyMono*" >/dev/null 2>&1; then
      echo "  [ok] font Berkeley Mono installed"
    else
      echo "  [!!] font Berkeley Mono not found in ~/Library/Fonts or /Library/Fonts"
    fi
    if [[ -d "/Applications/Rex.app" || -d "$HOME/Applications/Rex.app" ]]; then
      echo "  [ok] Rex.app installed"
    else
      echo "  [!!] Rex.app not found"
    fi
  fi

  echo ""
  check_nvim_tools
}

if [[ "$DO_CHECK" -eq 1 ]]; then
  step_check
fi
if [[ "$DO_LINK" -eq 1 ]]; then
  step_link
fi
if [[ "$DO_BREW" -eq 1 ]]; then
  step_brew
fi
if [[ "$DO_NVIM" -eq 1 ]]; then
  step_nvim
fi
if [[ "$DO_REX" -eq 1 ]]; then
  step_rex
fi
