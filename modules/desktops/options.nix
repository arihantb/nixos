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
    pavucontrol # volume mixer
    bluetui # bluetooth TUI

    # Screenshots and screen recording.
    grim
    slurp
    swappy
    inputs.hypr-contrib.packages.${pkgs.system}.grimblast
    wf-recorder

    powerMenuMode
    (script "power-menu" ./scripts/power-menu.sh)
    (script "record" ./scripts/record.sh) # screen record (screen, area, gif)
    (script "runbg" ./scripts/runbg.sh)
    (script "screenshot" ./scripts/screenshot.sh) # screenshot (copy/save/swappy)
    (script "show-keybinds" ./scripts/keybinds.sh) # list Hyprland binds
    (script "toggle_float" ./scripts/toggle_float.sh)
    (script "toggle_waybar" ./scripts/toggle_waybar.sh)
  ];
in
{
  options.desktops = mkOption {
    default = { };
    description = "Desktop sessions offered on the login screen.";
    type = types.attrsOf (
      types.submodule (
        { name, ... }:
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
                default = "JetBrainsMono Nerd Font 11";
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
            packages = commonPackages;
          };
        }
      )
    );
  };
}
