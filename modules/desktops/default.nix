{ lib, host, ... }:
let
  # Every theme in ./rices; a machine installs the ones its hosts/<name>/host.nix
  # lists. "minimal" is not a rice: it is always installed.
  available = lib.attrNames (
    lib.filterAttrs (_: type: type == "directory") (builtins.readDir ./rices)
  );
  wanted = lib.remove "minimal" (host.themes or [ ]);
  unknown = lib.subtractLists available wanted;
in
assert lib.assertMsg (unknown == [ ])
  "host.nix: unknown theme(s) ${lib.concatStringsSep ", " unknown}; available: minimal, ${lib.concatStringsSep ", " available}";
{
  imports = [
    ./options.nix
    ./session.nix
    ./minimal
  ]
  ++ map (name: ./rices + "/${name}") wanted;
}
