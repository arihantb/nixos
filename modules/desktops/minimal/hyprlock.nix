{ pkgs, login }:
let
  # The user name, padded to the box's width so that centring it left-aligns it.
  title = pkgs.writeShellScript "lock-title" ''
    printf '<span background="#${login.background}">%s</span>%*s' "$USER" $((32 - ''${#USER})) ""
  '';
in
pkgs.writeText "hyprlock.conf" ''
  animations {
      enabled = false
  }

  general {
      hide_cursor = true
      grace = 0
      ignore_empty_input = true
      text_trim = false
      # Stay red until typing starts again.
      fail_timeout = 86400000
  }

  background {
      monitor =
      color = rgb(${login.background})
  }

  input-field {
      monitor =
      size = 352, 42
      outline_thickness = 2
      rounding = 0
      outer_color = rgb(${login.border})
      inner_color = rgb(${login.background})
      font_color = rgb(${login.text})
      check_color = rgb(${login.border})
      fail_color = rgb(${login.error})
      font_family = JetBrainsMono Nerd Font
      fail_text =
      placeholder_text =
      dots_text_format = *
      dots_size = 0.28
      dots_spacing = 0.1
      dots_center = false
      fade_on_empty = false
      position = 0, 0
      halign = center
      valign = center
  }

  label {
      monitor =
      text = cmd[update:0] ${title}
      color = rgb(${login.border})
      font_size = 12
      font_family = JetBrainsMono Nerd Font
      position = 0, 20
      halign = center
      valign = center
      zindex = 10
  }

  label {
      monitor =
      text = Enter: unlock   Esc: clear
      color = rgb(${login.hint})
      font_size = 12
      font_family = JetBrainsMono Nerd Font
      position = 10, 0
      halign = left
      valign = bottom
  }
''
