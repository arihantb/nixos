{ pkgs, username, ... }:
# GUI apps from this machine on another Linux machine (running Wayland), over
# SSH. Both machines need waypipe. From the other machine:
#
#   waypipe ssh arihant@cfdvs zen-remote
#
# Use zen-remote, not zen-beta: a plain zen-beta finds the Zen already open on
# this machine's screen and opens its window there.
let
  # Zen as its own instance with its own profile (the usual one is locked while
  # the local Zen is open), so its window shows where it was started.
  zenRemote = pkgs.writeShellScriptBin "zen-remote" ''
    profile="$HOME/.zen-remote"
    mkdir -p "$profile"
    exec /etc/profiles/per-user/${username}/bin/zen-beta --no-remote --new-instance --profile "$profile" "$@"
  '';
in
{
  environment.systemPackages = [
    pkgs.waypipe
    zenRemote
  ];
}
