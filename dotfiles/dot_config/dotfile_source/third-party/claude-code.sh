# Gradual rollout of memory usage is underway. Force it to be enabled. 2026-02-23
export CLAUDE_CODE_DISABLE_AUTO_MEMORY=0

# Increase timeout for session end hooks. 2026-10-07
export CLAUDE_CODE_SESSIONEND_HOOKS_TIMEOUT_MS=5000

# Agent-only secrets resolve from 1Password per invocation, so no plaintext copy sits on
# disk and other shells never see them. The cc/ccd/cch aliases expand to `claude`, so
# they go through this too.
claude() {
    local refs_file="${XDG_CONFIG_HOME}/claude-env/refs.env"

    if [[ -r "${refs_file}" ]] && command -v op &>/dev/null; then
        # A dry run separates a 1Password failure (locked app, cancelled prompt, SSH
        # without the desktop app) from claude's own exit status, so only the former
        # falls back.
        if op run --env-file "${refs_file}" -- true; then
            # Masking pipes output through op, which breaks claude's terminal UI
            op run --no-masking --env-file "${refs_file}" -- claude "$@"
            return
        fi
        printf 'claude: could not load secrets from 1Password; starting without them\n' >&2
    fi

    command claude "$@"
}

alias cc="claude"
alias ccd="claude --dangerously-skip-permissions"
alias cch="claude --chrome"
