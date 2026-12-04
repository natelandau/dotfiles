if command -v mise >/dev/null; then
    # Activate mise for interactive shells so it manages tool versions and PATH.
    # Non-interactive shells rely on the shims dir added in 005-path.sh.tmpl.
    eval "$(mise activate "${ZSH_NAME:-bash}")"
fi
