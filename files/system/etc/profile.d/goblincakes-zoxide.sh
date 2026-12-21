# GOBLINCAKES: zoxide's `z <part of a folder name>` jumps to a folder used before (and `zi` picks
# with fzf). Yazi's own z key uses the same list. An own `zoxide init` in ~/.bashrc wins
# (this one stands back when `z` already exists).
if [ -n "${BASH_VERSION:-}" ] && [ -n "${PS1:-}" ] && command -v zoxide >/dev/null 2>&1 \
        && ! type z >/dev/null 2>&1; then
    eval "$(zoxide init bash)"
fi
