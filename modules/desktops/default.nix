{ lib, ... }:
let
  rices = lib.filterAttrs (_: type: type == "directory") (builtins.readDir ./rices);
in
{
  imports = [
    ./options.nix
    ./session.nix
    ./session.nix
    ./minimal
  ] ++ lib.mapAttrsToList (name: _: ./rices + "/${name}") rices;
}
