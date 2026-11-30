# Custom Oh My Zsh Configuration

Portable, secure Zsh configuration for easy Mac setup with optimized performance, secret management, and Claude Code integration.

## Quick Setup (New Mac)

1. **Install Oh My Zsh**
   ```bash
   sh -c "$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)"
   ```

2. **Clone this custom folder**
   ```bash
   cd ~/.oh-my-zsh
   rm -rf custom
   git clone --recurse-submodules git@github.com:Giorgiosaud/custom-oh-my-zsh-folder.git custom
   ```

3. **Use minimal .zshrc template**
   ```bash
   cat ~/.oh-my-zsh/custom/minimal-zshrc-template.txt > ~/.zshrc
   ```

4. **Install dependencies**
   ```bash
   brew install jq
   ```

5. **Store your secrets securely**
   ```bash
   put-secret "github_token" "your_github_token"
   ```

6. **Enable the global secret-scanning git hook** (runs on every commit of every repo)
   ```bash
   ln -sfn ~/.oh-my-zsh/custom/git-hooks ~/.git-hooks
   git config --global core.hooksPath ~/.git-hooks
   ```
   If this machine already had a `~/.git-hooks`, compare it with `git-hooks/` before replacing it.

7. **Claude Code**
   - Statusline: `claude-status-register` (see below), then restart Claude Code.
   - MCP credentials are **per machine**, never in this repo or in `envs`: resolve them with a
     `headersHelper` script in `~/.claude/scripts/` (Keychain or 1Password). See [CLAUDE.md](CLAUDE.md).

8. **(Optional) ws panel** — lives in its own repo; the plugin enables itself only when linked:
   ```bash
   ln -s <path-to-ws-repo> ~/.oh-my-zsh/custom/plugins/ws
   ws profiles && ws hooks --apply
   ```

9. **Reload shell**
   ```bash
   exec zsh
   ```

That's it. On reload, the plugins will automatically:
- Symlink `~/.vimrc` and install vim plugins (`vim-config`)
- Install the Claude API latency sampler via launchd (`claude-status`)
- Register the `claude_latency` Powerlevel10k segment
- Set up lazy-loaded version managers and completions

### Register Claude Code statusline (optional)

```bash
claude-status-register
```

> Fork this repo and use your own GitHub reference for personal customization

## What's Included

### Plugins

| Plugin | Description |
|--------|-------------|
| `envs` | Environment variables (FNM, Android SDK, etc.) |
| `paths` | PATH management for development tools |
| `apple-secret` | Secure secret management via macOS Keychain |
| `lazy-load` | Performance optimization (lazy-loads heavy plugins) |
| `aliases` | 60+ shortcuts for Laravel, Git, Modyo, etc. |
| `async-loader` | Async plugin loading |
| `lazy-version-managers` | Lazy-loaded fnm, rbenv, pyenv |
| `smart-npm` | Smart npm/pnpm/yarn detection |
| `docker-utils` | Docker shortcuts and utilities |
| `zsh-monitor` | Shell monitoring |
| `zsh-vi-mode` | Vi keybindings in the shell |
| `claude-status` | Claude API latency in p10k prompt + Claude Code statusline |
| `vim-config` | Centralized vim configuration with auto-setup |
| `reset-intelij` | JetBrains IDE trial reset utility |
| `zsh-autosuggestions` | Auto-completion (lazy-loaded) |
| `zsh-syntax-highlighting` | Syntax checking (lazy-loaded) |

### Theme
**Powerlevel10k** — Fast, customizable prompt with lean configuration

### Claude Code Integration (`claude-status`)
- Powerlevel10k segment auto-registered — shows API latency with color-coded levels
- Claude Code statusline — same indicator in the status bar (register with `claude-status-register`)
- macOS launchd job pings Anthropic's HTTP stack every 60s — no API key, no tokens
- Statistical thresholds adapt from 30-day rolling baseline (median + stdev)
- See `plugins/claude-status/README.md` for details

### Vim Configuration (`vim-config`)
- Auto-symlinks `~/.vimrc` and bootstraps vim-plug on first run
- Onedark theme, lightline statusline, FZF integration
- ALE linting, vim-surround, vim-commentary
- Cursor shape changes per mode (bar/block/underline)
- See `plugins/vim-config/vimrc` for full config

## File Structure

```
custom/
├── plugins/
│   ├── aliases/              # Shell aliases
│   ├── apple-secret/         # Keychain secret management
│   ├── async-loader/         # Async plugin loading
│   ├── claude-status/        # Claude API latency monitor + statusline
│   │   ├── latency-common.sh           # Shared cache reader
│   │   ├── latency-sampler.sh          # HTTP ping (run by launchd)
│   │   ├── sessions.py                 # Other Claude sessions that need you
│   │   ├── statusline.sh               # Claude Code statusline
│   │   └── com.giorgiosaud.claude.latency.plist  # launchd template
│   ├── docker-utils/         # Docker shortcuts
│   ├── envs/                 # Environment variables
│   ├── lazy-load/            # Lazy-loading framework
│   ├── lazy-version-managers/ # fnm, rbenv, pyenv
│   ├── paths/                # PATH management
│   ├── smart-npm/            # npm/pnpm/yarn detection
│   ├── ws -> (local link)    # Optional ws panel, own repo (git-ignored)
│   ├── vim-config/           # Centralized vim config
│   │   ├── vimrc                       # The vim configuration
│   │   └── vim-config.plugin.zsh       # Auto-symlink setup
│   ├── zsh-autosuggestions/  # (lazy-loaded)
│   ├── zsh-syntax-highlighting/  # (lazy-loaded)
│   └── zsh-vi-mode/          # Vi keybindings
├── git-hooks/
│   └── pre-commit            # Global secret scan (core.hooksPath)
├── themes/                   # Powerlevel10k theme
├── p10k-custom.zsh          # p10k overrides (version-controlled)
├── zshrc                    # Main configuration
├── minimal-zshrc-template.txt  # Template for ~/.zshrc
├── CLAUDE.md                # Rules for Claude sessions (public repo, secrets)
├── DEFINITIONS.md           # Complete reference
├── SECURITY.md              # Security best practices
└── FUTURE_IMPROVEMENTS.md   # Optimization opportunities
```

## Security

Secrets are managed via macOS Keychain — never hardcoded:
```bash
put-secret "github_token" "your_token_here"   # store
get-secret "github_token"                       # retrieve
```

See `SECURITY.md` and `plugins/apple-secret/README.md` for details.

- **Nothing secret is exported at shell start** (`envs`, `zshrc`, plugins): it would reach every
  process, Claude sessions included. Read secrets inside the function that uses them.
- **Client and MCP credentials** live in that machine's Claude config (`headersHelper`), not here.
- **Global pre-commit hook** (`git-hooks/pre-commit`) blocks likely secrets in staged lines of any
  repo. False positive: append `# secret-ok` to the line. It does **not** catch internal URLs or
  client names — this repo is public, review the diff before pushing.

## Maintenance

### Update submodule plugins
```bash
cd ~/.oh-my-zsh/custom/themes/powerlevel10k && git pull
cd ~/.oh-my-zsh/custom/plugins/zsh-autosuggestions && git pull
cd ~/.oh-my-zsh/custom/plugins/zsh-syntax-highlighting && git pull
```

### Update vim plugins
```bash
vim +PlugUpdate +qa
```

### Test shell startup speed
```bash
time zsh -i -c exit
```

## Troubleshooting

- **Slow startup**: Verify lazy-loading is enabled, run `time zsh -i -c exit`
- **Claude latency not showing**: Run `p10k reload`, check `launchctl list com.giorgiosaud.claude.latency`
- **Vim plugins missing**: Run `vim +PlugInstall +qa`
- **Icons not rendering**: Use a Nerd Font (MesloLGS NF recommended)
- **Secret not working**: Run `get-secret "github_token"` to test keychain
- **Commit blocked by the secret scan**: real secret → remove it; false positive → append `# secret-ok`
- **"plugin 'ws' not found"**: not possible anymore (ws enables itself only when linked); if seen, pull latest
- **Need details**: See `DEFINITIONS.md` for complete reference
