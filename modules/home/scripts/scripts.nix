{ pkgs, ... }:
let
  script = name: file: pkgs.writeScriptBin name (builtins.readFile file);
in
{
  home.packages = [
    (script "compress" ./scripts/compress.sh) # compress a file/folder
    (script "extract" ./scripts/extract.sh) # extract an archive
  ];
}
