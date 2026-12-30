#!/usr/bin/env bash
# ==============================================================================
# Rex macOS Bootstrap Script
# ==============================================================================
# Replays portable GUI/appearance/typography preferences into
# `com.superlogical.rex` on a new Mac without copying machine-bound state
# (`host-id`, `serverInstanceID`, `tsnet/`, session history, etc.).
#
# Usage:
#   ~/.config/rex/bootstrap-macos.sh             # apply (requires Rex.app quit)
#   ~/.config/rex/bootstrap-macos.sh --dry-run   # preview defaults commands
#   ~/.config/rex/bootstrap-macos.sh --force     # apply even if Rex.app runs
# ==============================================================================

set -euo pipefail

DOMAIN="com.superlogical.rex"
DRY_RUN=0
FORCE=0

usage() {
  cat <<'EOF'
Usage: bootstrap-macos.sh [OPTIONS]

Applies portable Rex macOS preferences (fonts, line height, padding, layout,
advanced transparency/blur, and remote/tailnet toggles) via `defaults write`.

Options:
  --dry-run   Print commands without modifying macOS preferences
  --force     Write preferences even if Rex.app is currently running
  -h, --help  Show this help message
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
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

if [[ "$(uname -s)" != "Darwin" ]]; then
  echo "Error: this script only supports macOS (Darwin)." >&2
  exit 1
fi

if [[ ! -d "/Applications/Rex.app" && ! -d "$HOME/Applications/Rex.app" ]]; then
  echo "Warning: Rex.app not found in /Applications or ~/Applications (writing defaults anyway)." >&2
fi

# Note: on macOS BSD pgrep excludes its own ancestor chain unless `-a` is passed.
if [[ "$DRY_RUN" -eq 0 && "$FORCE" -eq 0 ]] && pgrep -ax "Rex" >/dev/null 2>&1; then
  cat >&2 <<'EOF'
Error: Rex.app is currently running.
Quit Rex completely (Cmd+Q) first so in-memory preferences do not overwrite these
changes, then re-run this script (or pass --force to write anyway).
EOF
  exit 1
fi

apply_default() {
  if [[ "$DRY_RUN" -eq 1 ]]; then
    printf 'defaults write %q' "$DOMAIN"
    for arg in "$@"; do
      printf ' %q' "$arg"
    done
    printf '\n'
  else
    defaults write "$DOMAIN" "$@"
  fi
}

# --- Typography & Terminal (aligned with Ghostty) -----------------------------
apply_default Workspace.terminalFontName -string "Berkeley Mono"
apply_default Workspace.terminalFontPointSize -float 14
apply_default Workspace.terminalFallbackFontNames -array "PingFang SC"
apply_default Workspace.terminalCellHeightPercent -float 38
apply_default Workspace.terminalFontSmoothing -bool false
apply_default Workspace.terminalPaddingX -float 0
apply_default Workspace.terminalPaddingY -float 0
apply_default Workspace.terminalOptionKeyBehavior -string "actsAsAlt"

# --- Workspace Layout & Inactive Panes ----------------------------------------
apply_default Workspace.appearance -string "dark"
apply_default Workspace.tabStyle -string "vertical"
apply_default Workspace.tabBarEdge -string "top"
apply_default Workspace.tabIconTintMode -string "off"
apply_default Workspace.paneDensity -string "compact"
apply_default Workspace.sidebarPosition -string "left"
apply_default Workspace.sidebarWidth -float 208
apply_default Workspace.toolbarBehavior -string "alwaysShow"
apply_default Workspace.inactivePaneContentOpacity -float 0.95
apply_default Workspace.inactivePaneFadeMode -string "both"
apply_default Workspace.usesStandardInactiveWindowPaneStyles -bool true
apply_default Workspace.activityGrouping -string "priority"
apply_default Workspace.sshAgentChoice -string "system"

# --- Developer Mode & Advanced Transparency / Blur ----------------------------
apply_default rex.developer-mode-enabled -bool true
apply_default Workspace.experiments.isAdvancedAppearanceEnabled -bool true
apply_default Workspace.usesAdvancedCustomization -bool true
apply_default Workspace.interfaceStyle -string "blendTheme"
apply_default Workspace.windowTransparencyPercent -int 40
apply_default Workspace.windowBlurPercent -int 100

# --- Server, Remote Control & Agents ------------------------------------------
apply_default rex.client.remoteControl -bool true
apply_default rex.server.tailnet-enabled -bool true
apply_default rex.server.automatic-restart-enabled -bool true
apply_default rex.agents.names-sessions -bool true

# --- Post-flight reminders ----------------------------------------------------
echo ""
if [[ "$DRY_RUN" -eq 1 ]]; then
  echo "[dry-run] No preferences were modified."
else
  echo "Applied portable Rex preferences to $DOMAIN."
fi

if ! compgen -G "$HOME/Library/Fonts/BerkeleyMono*" >/dev/null 2>&1 \
   && ! compgen -G "/Library/Fonts/BerkeleyMono*" >/dev/null 2>&1; then
  echo "Reminder: 'Berkeley Mono' font was not detected in ~/Library/Fonts or /Library/Fonts."
fi

if [[ ! -f "$HOME/.config/rex/init.lua" ]]; then
  echo "Reminder: ~/.config/rex/init.lua not found. Link your dotfiles ~/.config first."
fi

cat <<'EOF'

Next steps on a fresh Mac:
  1. Launch Rex.app and sign in / configure any remote hosts.
  2. Inside a Rex terminal, run `theme noir` (or your preferred theme) to import
     the color palette into Rex.
  3. Optional: verify init.lua with `"/Applications/Rex.app/Contents/Helpers/Rex Server.rex/Contents/MacOS/rex" config check`.
EOF
