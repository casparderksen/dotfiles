#!/usr/bin/env bash

set -euo pipefail

# ── Helpers ──────────────────────────────────────────────────────────────────

BOLD="\033[1m"
GREEN="\033[0;32m"
YELLOW="\033[0;33m"
RED="\033[0;31m"
RESET="\033[0m"

info()    { echo -e "${BOLD}${GREEN}▶ $*${RESET}"; }
warn()    { echo -e "${YELLOW}⚠ $*${RESET}"; }
error()   { echo -e "${RED}✖ $*${RESET}" >&2; exit 1; }
divider() { echo -e "\n${BOLD}────────────────────────────────────────${RESET}"; }


# ── Checks ────────────────────────────────────────────────────────────────────

divider
info "Checking Claude Code installed..."

if command -v claude &>/dev/null; then
    info "Found claude command..."
else
    error "Claude Code not installed - exiting."
fi

# ── Install plugins ───────────────────────────────────────────────────────────

divider
info "Installing plugins..."

add_claude_marketplace() {
  local repo="$1"
  local installed
  installed=$(claude plugin marketplace list --json | jq -r --arg repo "$repo" \
      '.[] | select(.repo == $repo) | .repo')

  if [[ -n "$installed" ]]; then
    info "Claude marketplace already added: ${repo}"
  else
    info "adding Claude marketplace: ${repo}..."
    claude plugin marketplace add "${repo}"
  fi
}

install_claude_plugin() {
  local plugin="$1"
  local installed
  installed=$(claude plugin list --json | jq -r --arg name "$plugin" \
      '.[] | select(.id == $name) | .id')

  if [[ -n "$installed" ]]; then
    info "Updating Claude plugin: ${plugin}..."
    claude plugin update "${plugin}"
  else
    info "Installing Claude plugin: ${plugin}..."
    claude plugin install "${plugin}"
  fi
}

add_claude_marketplace anthropics/skills
add_claude_marketplace JuliusBrussee/caveman

install_claude_plugin caveman@caveman
install_claude_plugin claude-md-management@claude-plugins-official
install_claude_plugin context7@claude-plugins-official
install_claude_plugin frontend-design@claude-plugins-official
install_claude_plugin skill-creator@claude-plugins-official
install_claude_plugin superpowers@claude-plugins-official
install_claude_plugin typescript-lsp@claude-plugins-official
install_claude_plugin jdtls-lsp@claude-plugins-official

# ── Disable infrequently used plugins ─────────────────────────────────────────

divider
info "Disabling infrequently used plugins..."

disable_claude_plugin() {
  local plugin="$1"
  local enabled
  enabled=$(claude plugin list --json | jq -r --arg name "$plugin" \
      '.[] | select(.id | startswith($name + "@")) | .enabled')

  if [[ "$enabled" == "true" ]]; then
    info "Disabling Claude plugin: ${plugin}..."
    claude plugin disable "${plugin}"
  elif [[ "$enabled" == "false" ]]; then
    info "Claude plugin already disabled: ${plugin}"
  else
    warn "Claude plugin not found: ${plugin}"
  fi
}

disable_claude_plugin frontend-design

# ── Install skills ────────────────────────────────────────────────────────────

divider
info "Installing skills..."

# `add` installs or updates to the latest commit of the source, and records the skill in
# ~/.agents/.skill-lock.json. `--symlink` is required: with one agent, the CLI copies by default.
# `add` skips an unknown skill name, and falls back to a copy if a symlink fails, without an
# error exit. So check each skill afterwards.
install_claude_skills() {
  local pkg="$1"
  shift
  info "Installing skills from ${pkg}: $*..."
  npx --yes skills@latest add "${pkg}" -g -y --agent claude-code --symlink --skill "$@"

  local skill
  for skill in "$@"; do
    [[ -L "${HOME}/.claude/skills/${skill}" && \
       "${HOME}/.claude/skills/${skill}" -ef "${HOME}/.agents/skills/${skill}" ]] \
      || error "Skill not symlinked to ~/.agents/skills: ${skill}"
    jq -e --arg name "$skill" --arg pkg "$pkg" '.skills[$name].source == $pkg' \
        "${HOME}/.agents/.skill-lock.json" > /dev/null \
      || error "Skill not in ~/.agents/.skill-lock.json with source ${pkg}: ${skill}"
  done
}

install_claude_skills mattpocock/skills \
    grill-me \
    grilling \
    handoff \
    teach

install_claude_skills casparderksen/skills \
    living-docs \
    product-vision \
    requirements \
    glossary \
    adr-for-agents \
    adr-for-humans \
    readme-docs \
    contributing-docs \
    user-docs \
    code-of-conduct \
    software-design \
    hex-architecture \
    hex-architecture-review \
    java \
    java-code-quality-review \
    maven \
    database-migrations \
    emfatic \
    sandbox \
    worktree


# ── List installed plugins ────────────────────────────────────────────────────

divider
info "Installed plugins:"

claude plugin list | tail +2

# ── List installed MCP servers ────────────────────────────────────────────────

divider
info "Installed MCP servers:"

claude mcp list | tail +2

# ── List installed skills ──────────────────────────────────────────────────────

divider
info "Installed skills:"

npx skills@latest ls -g | tail +2

# ── Done ──────────────────────────────────────────────────────────────────────

divider
echo ""
echo -e "${BOLD}${GREEN}✔ Claude Code setup complete!${RESET}"
echo ""
