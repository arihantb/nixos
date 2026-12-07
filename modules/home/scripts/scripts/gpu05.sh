#!/usr/bin/env bash
# Open a project from gpu05 in local nvim, over an sshfs mount.
#
#   gpu05              open ~/projects on gpu05
#   gpu05 <project>    open ~/projects/<project>
#   gpu05 -u           unmount
set -euo pipefail

host=gpu05
remote_dir=projects # relative to the remote home
mnt="$HOME/remote/$host"

is_mounted() { mountpoint -q "$mnt"; }

if [[ ${1:-} == -u ]]; then
	is_mounted && fusermount3 -u "$mnt" && echo "Unmounted $mnt"
	exit 0
fi

mkdir -p "$mnt"

# A dropped connection leaves a dead mount behind ("Transport endpoint is not connected").
if ! is_mounted && ! ls "$mnt" >/dev/null 2>&1; then
	fusermount3 -uz "$mnt" 2>/dev/null || true
fi

if ! is_mounted; then
	sshfs "$host:$remote_dir" "$mnt" \
		-o reconnect,ServerAliveInterval=15,ServerAliveCountMax=3 \
		-o idmap=user,compression=no \
		-o cache_timeout=60,dir_cache=yes,kernel_cache
fi

target="$mnt/${1:-}"
[[ -d $target ]] || { echo "No such project: ${1:-}" >&2; ls "$mnt" >&2; exit 1; }

cd "$target"
exec nvim .
