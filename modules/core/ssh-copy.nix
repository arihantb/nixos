{ pkgs, ... }:
let
  deps = pkgs.lib.makeBinPath [
    pkgs.wl-clipboard
    pkgs.coreutils
    pkgs.openssh
    pkgs.gnugrep
  ];

  # receives text from the other machine and puts it in the local clipboard
  clip-recv = pkgs.writeShellScriptBin "clip-recv" ''
    export PATH=${deps}:$PATH
    export XDG_RUNTIME_DIR=/run/user/$(id -u)
    export WAYLAND_DISPLAY=$(ls $XDG_RUNTIME_DIR | grep -m1 '^wayland-[0-9]*$')
    data=$(cat)
    printf %s "$data" | sha256sum | cut -d' ' -f1 > "$XDG_RUNTIME_DIR/clip-sync.last"
    printf %s "$data" | wl-copy >/dev/null 2>&1
  '';

  # sends local clipboard changes to the other machine (skips echoes)
  clip-send = pkgs.writeShellScriptBin "clip-send" ''
    export PATH=${deps}:$PATH
    state="$XDG_RUNTIME_DIR/clip-sync.last"
    data=$(cat)
    h=$(printf %s "$data" | sha256sum | cut -d' ' -f1)
    [ "$h" = "$(cat "$state" 2>/dev/null)" ] && exit 0
    printf %s "$h" > "$state"
    printf %s "$data" | ssh -o BatchMode=yes -o ConnectTimeout=3 "$1" clip-recv
  '';
in
{
  environment.systemPackages = [
    pkgs.wl-clipboard
    clip-recv
    clip-send
  ];
}
