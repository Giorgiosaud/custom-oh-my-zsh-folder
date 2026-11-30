# Smart Package Manager
# Auto-detects and uses the correct package manager based on lockfile
# Supports: npm, yarn, pnpm, bun

# Detect package manager from lockfile.
#
# Two leading underscores, deliberately. Tools that snapshot the shell
# environment (Claude Code does) drop every function whose name starts with a
# SINGLE underscore, because that is the whole zsh completion system. The `npm`
# wrapper below survives that filter, so a `_`-prefixed helper leaves it calling
# a function that no longer exists. `__` survives.
__detect_package_manager() {
  if [[ -f bun.lockb ]]; then
    echo "bun"
  elif [[ -f pnpm-lock.yaml ]]; then
    echo "pnpm"
  elif [[ -f yarn.lock ]]; then
    echo "yarn"
  elif [[ -f package-lock.json ]]; then
    echo "npm"
  else
    echo "npm"  # Default to npm
  fi
}

# Smart npm wrapper
npm() {
  local pm
  pm=$(__detect_package_manager 2>/dev/null)

  # If detection is unavailable for any reason, run real npm rather than an
  # empty command name — `command $pm "$@"` with an empty pm silently runs the
  # first argument as the command ("npm run docs" tries to exec "run").
  if [[ -z "$pm" || "$pm" == "npm" ]]; then
    command npm "$@"
    return
  fi

  echo "→ Using $pm (detected from lockfile)"
  command "$pm" "$@"
}

# Smart package manager aliases
alias ni='npm install'
alias nr='npm run'
alias nrd='npm run dev'
alias nrb='npm run build'
alias nrt='npm run test'
alias ns='npm start'

# Show which package manager is detected
which-pm() {
  local pm=$(__detect_package_manager)
  echo "Package manager: $pm"

  if command -v $pm &> /dev/null; then
    echo "Version: $(command $pm --version | head -1)"
  else
    echo "⚠️  $pm is not installed"
  fi
}

# Project info
project-info() {
  if [[ ! -f package.json ]]; then
    echo "✗ Not a Node.js project (no package.json)"
    return 1
  fi

  echo "Project: $(node -p "require('./package.json').name || 'unnamed'")"
  echo "Version: $(node -p "require('./package.json').version || 'n/a'")"
  echo "Node: $(node -v 2>/dev/null || echo 'not found')"
  echo "Package Manager: $(__detect_package_manager)"

  # Check for scripts
  local scripts=$(node -p "Object.keys(require('./package.json').scripts || {}).join(', ')" 2>/dev/null)
  if [[ -n "$scripts" && "$scripts" != "undefined" ]]; then
    echo "Scripts: $scripts"
  fi
}
