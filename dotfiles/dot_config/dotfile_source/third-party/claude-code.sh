# Gradual rollout of memory usage is underway. Force it to be enabled. 2026-02-23
export CLAUDE_CODE_DISABLE_AUTO_MEMORY=0

# Increase timeout for session end hooks. 2026-10-07
export CLAUDE_CODE_SESSIONEND_HOOKS_TIMEOUT_MS=5000

# Agent-only secrets load per invocation so other shells and their children never
# see them. The cc/ccd/cch aliases expand to `claude`, so they go through this too.
claude() {
    if [[ -r "${XDG_CONFIG_HOME}/claude-env/vars" ]]; then
        (
            set -a
            # shellcheck disable=SC1091
            . "${XDG_CONFIG_HOME}/claude-env/vars"
            set +a
            command claude "$@"
        )
    else
        command claude "$@"
    fi
}

alias cc="claude"
alias ccd="claude --dangerously-skip-permissions"
alias cch="claude --chrome"
