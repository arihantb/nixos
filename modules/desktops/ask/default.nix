# SUPER+S in every desktop: a one-line box that asks a model and shows only the
# answer (./shell.qml), and `ask` for the terminal (./ask.py).
#
# Called from ../options.nix once per desktop. The box's look is that desktop's
# `ask` settings over defaults from its login colours, written into the config
# as Style.qml. Each desktop so gets its own config path, and with it its own
# Quickshell instance: one desktop's box never answers another's SUPER+S.
#
# Colours are QML colours: "#rrggbb", or "#aarrggbb" with alpha first.
{
  inputs,
  lib,
  pkgs,
}:
let
  # Same Quickshell as the waifu shell (a newer nixpkgs than the system).
  shellPkgs = inputs.nixpkgs-shell.legacyPackages.${pkgs.stdenv.hostPlatform.system};
  quickshell = "${shellPkgs.quickshell}/bin/quickshell";

  python = pkgs.python3.withPackages (p: [ p.anthropic ]);
  ask = pkgs.writeShellScriptBin "ask" ''
    exec ${python}/bin/python3 -I ${./ask.py} "$@"
  '';
in
{
  name,
  login,
  font,
  radius,
  style,
}:
let
  family =
    let
      m = builtins.match "(.*) [0-9.]+" font;
    in
    if m == null then font else builtins.head m;

  # Plain defaults from the login palette: a box in the background colour, a
  # border in the login border colour, selection and hover inverted.
  look = {
    cmd = "${ask}/bin/ask";

    width = 720;
    top = 0.16; # card's top edge, as a fraction of the screen height
    backdrop = "transparent"; # covers the screen behind the card
    shadow = false;

    bg = "#${login.background}";
    fg = "#${login.text}";
    hint = "#${login.hint}";
    error = "#${login.error}";
    accent = "#${login.border}"; # prompt, spinner, "copied"
    border = "#${login.border}";
    borderWidth = 2;
    inherit radius;
    padding = 14;
    spacing = 10;

    inputBg = "transparent";
    inputBorder = "transparent";
    inputBorderFocus = "transparent";
    inputRadius = 0;
    inputHeight = 0;
    inputPadX = 0;
    inputPadY = 2;

    codeBg = "#${login.background}";
    codeFg = "#${login.text}";
    codeBorder = "#${login.hint}";
    codeBorderWidth = 1;
    codeRadius = 0;
    codePadX = 10;
    codePadY = 8;
    hoverBg = "#${login.border}";
    hoverFg = "#${login.background}";
    hoverBorder = "#${login.border}";

    selectBg = "#${login.border}";
    selectFg = "#${login.background}";

    font = family;
    inputSize = 16;
    textSize = 14;
    smallSize = 11;
    prompt = ">";
    spinner = [
      "-"
      "\\"
      "|"
      "/"
    ];
    placeholder = "Ask anything: a command, a nix package, a fact...";
  }
  // style;

  styleQml = pkgs.writeText "Style.qml" ''
    import QtQuick

    QtObject {
    ${
      lib.concatStrings (
        lib.mapAttrsToList (k: v: "    readonly property var ${k}: ${builtins.toJSON v}\n") look
      )
    }}
  '';

  shellConfig = pkgs.runCommand "quick-ask-${name}" { } ''
    mkdir $out
    cp ${./shell.qml} $out/shell.qml
    cp ${styleQml} $out/Style.qml
  '';
in
pkgs.symlinkJoin {
  name = "quick-ask";
  paths = [
    ask
    (pkgs.writeShellScriptBin "quick-ask" ''
      # Only Quickshell's own Qt modules, never the system's.
      unset QML2_IMPORT_PATH QML_IMPORT_PATH QT_PLUGIN_PATH QT_QPA_PLATFORMTHEME
      # Started once, then it stays in the background and opens instantly.
      ${quickshell} ipc -p ${shellConfig} call ask toggle >/dev/null 2>&1 ||
        exec ${quickshell} -p ${shellConfig} --no-duplicate --daemonize >/dev/null 2>&1
    '')
  ];
}
