#!/usr/bin/env bash
# negativo17's repo (fedora-multimedia) off in the finished image. Universal Blue switches it on in
# /etc/dnf/repos.override.d for its own build and leaves it on. With packages layered (Config → Kalender),
# rpm-ostree reads every enabled repo on each update, and when negativo17.org was down (22 Dec) the whole
# update stopped on its GPG key – despite skip_if_unavailable. What we have from there is in the image already.
# Keep this after everything that installs packages and before check-layerable.sh.
set -oue pipefail

repo=fedora-multimedia
dnf5 config-manager setopt "$repo.enabled=0"

# Read the list first: with a pipe, a failing dnf5 would look like "not enabled"
enabled=$(dnf5 repolist --enabled)
if grep -q -E "^$repo([[:space:]]|$)" <<<"$enabled"; then
    echo "disable-multimedia-repo: $repo is still enabled:" >&2
    echo "$enabled" >&2
    exit 1
fi
if ! grep -q -E "^fedora([[:space:]]|$)" <<<"$enabled"; then
    echo "disable-multimedia-repo: Fedora's own repo is missing from the list – can't trust the check:" >&2
    echo "$enabled" >&2
    exit 1
fi
echo "$repo is off in the image"
