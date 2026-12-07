#!/usr/bin/env bash
# The keybinds, as "SUPER + SHIFT + Q = what it does", from the running Hyprland
# (each bind's description is set by modules/desktops/hyprland-lua.nix).

keybinds=$(hyprctl binds -j | jq -r '
  .[] | select(.mouse | not) | . as $b
  | [[64, "SUPER"], [4, "CTRL"], [8, "ALT"], [1, "SHIFT"]]
  | map(select(($b.modmask / .[0] | floor) % 2 == 1) | .[1]) + [$b.key]
  | "\(join(" + ")) = \($b.description)"')
rofi -dmenu <<< "$keybinds"
