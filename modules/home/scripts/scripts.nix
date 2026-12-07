{ pkgs, ... }:
let
  script = name: file: pkgs.writeScriptBin name (builtins.readFile file);
in
{
  home.packages = [
    pkgs.sshfs # mount remote dirs (used by gpu05)
    (script "gpu05" ./scripts/gpu05.sh) # open a gpu05 project in nvim over sshfs
    (script "compress" ./scripts/compress.sh) # compress a file/folder
    (script "extract" ./scripts/extract.sh) # extract an archive
  ];
}
