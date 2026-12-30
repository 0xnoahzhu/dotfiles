# dotfiles

Personal macOS / Linux terminal and Neovim 0.13+ dotfiles (Ghostty, Rex, Tmux, Zsh, Starship, and zero-Mason native LSP setup).

## Quick Start

```bash
git clone git@github.com:0xnoahzhu/dotfiles.git ~/GitHub/dotfiles
cd ~/GitHub/dotfiles

# Run everything (symlinks + Brewfile + Neovim toolchain + Rex macOS defaults)
./bootstrap.sh

# Or preview commands without making changes
./bootstrap.sh --dry-run
```

You can also run individual steps or audit your current machine:

```bash
./bootstrap.sh --link    # Symlink ~/.config and ~/.zshrc
./bootstrap.sh --brew    # Install CLI tools & native LSP/formatters from Brewfile
./bootstrap.sh --nvim    # Install npm/rustup LSPs & formatters and bootstrap vim.pack
./bootstrap.sh --rex     # Apply portable Rex macOS preferences (quit Rex.app first)
./bootstrap.sh --check   # Read-only audit of symlinks, fonts, and all 24 Neovim tools
```

Pass `--force` to back up and replace existing `~/.config` / `~/.zshrc` targets (or write Rex defaults while Rex is running).

## Neovim 0.13+ Toolchain (Zero-Mason)

Neovim uses native `vim.pack` (`nvim-pack-lock.json`) for headless plugins and native `vim.lsp` for 16 language servers without `mason.nvim`. All 24 expected binaries (verified inside Neovim via `:Tools` or `<Space>lt`) are installed across:

- **Homebrew (`Brewfile`)**: `neovim`, `tmux`, `git`, `ripgrep`, `fd`, `lazygit`, `tree-sitter-cli`, `starship`, `atuin`, `zoxide`, `uv`, `gopls`, `gofumpt`, `lua-language-server`, `marksman`, `buf`, `ruff`, `stylua`, `shfmt`
- **Node (`./bootstrap.sh --nvim`)**: `@vtsls/language-server`, `vscode-langservers-extracted` (ESLint / HTML / CSS / JSON), `@tailwindcss/language-server`, `pyright`, `bash-language-server`, `dockerfile-language-server-nodejs`, `@microsoft/compose-language-service`, `@fsouza/prettierd`
- **Rust (`./bootstrap.sh --nvim`)**: `rust-analyzer` and `rustfmt` via `rustup component add`

On first launch, `vim.pack` automatically installs the locked plugins and `nvim-treesitter` compiles parsers using `tree-sitter-cli`.

## Rex (macOS) Setup

Keybindings (`~/.config/rex/init.lua`) and isolated theme switching (`~/.config/themes/apply-theme`) work automatically once `~/.config` is symlinked. Because Rex stores GUI preferences in macOS `defaults` rather than `init.lua`:

1. Install **Rex.app** into `/Applications/Rex.app` and install the required fonts into `~/Library/Fonts/` (`Berkeley Mono`, plus `TmuxStatusIcons.ttf` if using tmux/Ghostty).
2. Quit **Rex.app** completely (`Cmd+Q`), then apply the portable preferences:

```bash
./bootstrap.sh --rex
# Or invoke directly:
# ~/.config/rex/bootstrap-macos.sh --dry-run
```

3. Launch **Rex.app**, sign in / configure remote hosts, and import your color palette inside a Rex terminal:

```bash
theme noir
```

> **Note:** Do not copy `~/Library/Application Support/rex/` or overwrite `~/Library/Preferences/com.superlogical.rex.plist` directly between machines, as they contain machine-specific identifiers (`host-id`, `serverInstanceID`, and Tailnet node state).

## Optional Environment Variables

### Java

```bash
export NVIM_JDK_ROOT_PATH=/Library/Java/JavaVirtualMachines

export NVIM_JDK_17_HOME=$NVIM_JDK_ROOT_PATH/graalvm-jdk-17.0.8+9.1/Contents/Home
export NVIM_JDK_21_HOME=$NVIM_JDK_ROOT_PATH/graalvm-jdk-21+35.1/Contents/Home

export NVIM_DEFAULT_JDK=$NVIM_JDK_21_HOME/bin/java

export JAVA_RUNTIMES="{
  \"JavaSE-17\":\"${NVIM_JDK_17_HOME}\",
  \"JavaSE-21\":\"${NVIM_JDK_21_HOME}\"
}"
```

### Obsidian (`obsidian.nvim`)

```bash
OBSIDIAN_VAULT_NOAH="$HOME/Library/Mobile Documents/iCloud~md~obsidian/Documents/Noah's Vault"

export OBSIDIAN_VAULTS="{
  \"noah\":\"${OBSIDIAN_VAULT_NOAH}\"
}"
```
