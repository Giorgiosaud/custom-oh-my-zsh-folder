# Modyo Aliases

# Run any command with Modyo creds resolved from 1Password.
# The project's .env holds `op://` references (not the real bearer token);
# `op run` resolves them and injects the values into the child process env
# before node/npm starts. Run from the project root (where .env lives).
#
# Usage:
#   modyo-run npm run pull:widgets
#   modyo-run node scripts/pull/snippets.mjs
alias modyo-run='op run --no-masking --env-file=.env --'
