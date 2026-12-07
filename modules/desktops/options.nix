{
  inputs,
  lib,
  pkgs,
  ...
}:
let
  inherit (lib) mkOption types;

  # Same value type as Home Manager's Hyprland module.
  hyprValue =
    with types;
    nullOr (oneOf [
      bool
      int
      float
      str
      path
      (attrsOf hyprValue)
      (listOf hyprValue)
    ])
    // {
      description = "Hyprland configuration value";
    };

  # Tools the shared keybinds in ./common.nix rely on.
  script = name: file: pkgs.writeScriptBin name (builtins.readFile file);
  powerMenuMode = script "rofi-power-menu" ./scripts/rofi-power-menu.sh;
  commonPackages = with pkgs; [
    brightnessctl
    playerctl # media keys
    wl-clipboard # wl-copy / wl-paste
    cliphist # clipboard history (SUPER+V)
    libnotify # notify-send (used by scripts)
    bluetui # bluetooth TUI

    # Screenshots and screen recording.
    grim
    slurp
    swappy
    inputs.hypr-contrib.packages.${pkgs.stdenv.hostPlatform.system}.grimblast
    wf-recorder

    jq # display-mode reads `hyprctl -j`

    powerMenuMode
    # SUPER+D, SUPER+V and SUPER+SHIFT+ESCAPE run these; a desktop can ship its own.
    (pkgs.writeShellScriptBin "app-launcher" "pkill rofi || exec rofi -show drun")
    (pkgs.writeShellScriptBin "clipboard-menu" "cliphist list | rofi -dmenu | cliphist decode | wl-copy")
    (script "power-menu" ./scripts/power-menu.sh)
    (script "display-mode" ./scripts/display-mode.sh) # projector: extend / mirror / external only (SUPER+SHIFT+P)
    (script "record" ./scripts/record.sh) # screen record (screen, area, gif)
    (script "runbg" ./scripts/runbg.sh)
    (script "screenshot" ./scripts/screenshot.sh) # screenshot (copy/save/swappy)
    (script "show-keybinds" ./scripts/keybinds.sh) # list Hyprland binds
    (script "toggle_float" ./scripts/toggle_float.sh)
    (script "toggle_waybar" ./scripts/toggle_waybar.sh)
  ];

  # SUPER+S: ask an AI model (./ask), in each desktop's colours.
  quickAsk = import ./ask { inherit inputs lib pkgs; };
in
{
  options.desktops = mkOption {
    default = { };
    description = "Desktop sessions offered on the login screen.";
    type = types.attrsOf (
      types.submodule (
        { name, config, ... }:
        {
          options = {
            title = mkOption {
              type = types.str;
              default = name;
              description = "Name shown on the login screen.";
            };

            hyprland = mkOption {
              type = hyprValue;
              description = "Hyprland settings, merged with ./common.nix.";
            };

            packages = mkOption {
              type = types.listOf types.package;
              description = "Packages that exist only inside this desktop.";
            };

            wrap = mkOption {
              default = { };
              description = "Programs that always get these arguments inside this desktop.";
              type = types.attrsOf (
                types.submodule {
                  options = {
                    package = mkOption { type = types.package; };
                    args = mkOption { type = types.listOf types.str; };
                  };
                }
              );
            };

            environment = mkOption {
              type = types.attrsOf types.str;
              default = { };
              description = "Environment variables set only in this desktop.";
            };

            ask = mkOption {
              type = types.attrsOf types.anything;
              default = { };
              description = "Look of the SUPER+S answer box: overrides for the defaults in ./ask/default.nix.";
            };

            kittyConfig = mkOption {
              type = types.path;
              description = "kitty.conf.";
            };

            notificationDaemon = mkOption {
              type = types.str;
              description = "Command D-Bus starts when the first notification arrives.";
            };

            theme = {
              gtk = mkOption { type = types.str; };
              icons = mkOption { type = types.str; };
              cursor = mkOption { type = types.str; };
              cursorSize = mkOption {
                type = types.int;
                default = 24;
              };
              font = mkOption {
                type = types.str;
                default = "Maple Mono NF 10.5";
              };
            };

            # Colours (rrggbb) of the login screen while this desktop is selected.
            login =
              let
                colour =
                  default:
                  mkOption {
                    type = types.strMatching "[0-9a-fA-F]{6}";
                    inherit default;
                  };
              in
              {
                background = colour "000000";
                border = colour "cccccc";
                text = colour "cccccc";
                hint = colour "707070";
                error = colour "e05050";
                doubleBorder = mkOption {
                  type = types.bool;
                  default = false;
                };
              };
          };

          config = {
            hyprland = import ./common.nix;
            packages = commonPackages ++ [
              (quickAsk {
                inherit name;
                inherit (config) login;
                style = config.ask;
                inherit (config.theme) font;
                radius = config.hyprland.decoration.rounding or 10;
              })
            ];
          };
        }
      )
    );
  };
}
