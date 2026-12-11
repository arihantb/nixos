{
  "$mainMod" = "SUPER";

  exec-once = [
    "wl-paste --watch cliphist store"
    # send copied text to the nixos machine (clip-send: modules/home/ssh-copy.nix)
    "wl-paste --type text --watch clip-send nixos"
  ];

  input = {
    kb_layout = "us";
    numlock_by_default = true;
    repeat_delay = 300;
    repeat_rate = 50;
    follow_mouse = 2;
    float_switch_override_focus = 0;
    mouse_refocus = 0;
    sensitivity = 0;
    touchpad.natural_scroll = true;
  };

  general = {
    layout = "dwindle";
  };

  misc = {
    # No built-in wallpaper or logo.
    disable_hyprland_logo = true;
    disable_splash_rendering = true;
    force_default_wallpaper = 0;

    # (Hyprland only redraws on change by default now: debug.vfr.)

    disable_autoreload = true;
    always_follow_on_dnd = true;
    enable_swallow = true;
    swallow_regex = "^(kitty)$";
    focus_on_activate = true;
    on_focus_under_fullscreen = 2; # a window that gets focus ends fullscreen
    middle_click_paste = false;
  };

  xwayland.force_zero_scaling = true;

  # Keyboard-interactive layers (launchers, menus) keep focus when the mouse moves.
  layers.layers_hog_keyboard_focus = true;

  # (HDR from apps through the colour-management protocol needs no switch any more.)

  dwindle = {
    force_split = 2;
    use_active_for_splits = true;
    preserve_split = true;
  };

  binds.movefocus_cycles_fullscreen = true;

  bind = [
    "$mainMod, F1, exec, show-keybinds"

    # apps
    "$mainMod, Return, exec, kitty"
    "ALT, Return, exec, [float; size 1111 700] kitty"
    "$mainMod SHIFT, Return, exec, [fullscreen] kitty"
    "$mainMod, B, exec, [workspace 1 silent] zen-beta"
    "$mainMod, S, exec, quick-ask" # ask an AI: command, nix package, quick fact
    "$mainMod, E, exec, kitty -e yazi"
    "ALT, E, exec, [float; size 1111 700] kitty -e yazi"
    "CTRL SHIFT, Escape, exec, [float; size 1111 700] kitty -e btop"

    # session
    "ALT, Escape, exec, hyprlock"
    "$mainMod, Escape, exec, hyprlock"
    "$mainMod SHIFT, Escape, exec, power-menu"

    # windows
    "$mainMod, Q, killactive,"
    "$mainMod, F, fullscreen, 0"
    "$mainMod SHIFT, F, fullscreen, 1"
    "$mainMod, Space, exec, toggle_float"
    "$mainMod, P, pseudo,"
    "$mainMod, X, togglesplit,"
    "$mainMod SHIFT, B, exec, toggle_waybar"

    # screenshot
    ",Print, exec, screenshot --copy"
    "$mainMod, Print, exec, screenshot --save"
    "$mainMod SHIFT, Print, exec, screenshot --swappy"

    # clipboard manager
    "$mainMod, V, exec, clipboard-menu"

    # focus
    "$mainMod, left,  movefocus, l"
    "$mainMod, right, movefocus, r"
    "$mainMod, up,    movefocus, u"
    "$mainMod, down,  movefocus, d"
    "$mainMod, h, movefocus, l"
    "$mainMod, j, movefocus, d"
    "$mainMod, k, movefocus, u"
    "$mainMod, l, movefocus, r"

    "CTRL ALT, up, focuswindow, floating"
    "CTRL ALT, down, focuswindow, tiled"

    # workspaces
    "$mainMod, 1, workspace, 1"
    "$mainMod, 2, workspace, 2"
    "$mainMod, 3, workspace, 3"
    "$mainMod, 4, workspace, 4"
    "$mainMod, 5, workspace, 5"
    "$mainMod, 6, workspace, 6"
    "$mainMod, 7, workspace, 7"
    "$mainMod, 8, workspace, 8"
    "$mainMod, 9, workspace, 9"
    "$mainMod, 0, workspace, 10"

    "$mainMod SHIFT, 1, movetoworkspacesilent, 1"
    "$mainMod SHIFT, 2, movetoworkspacesilent, 2"
    "$mainMod SHIFT, 3, movetoworkspacesilent, 3"
    "$mainMod SHIFT, 4, movetoworkspacesilent, 4"
    "$mainMod SHIFT, 5, movetoworkspacesilent, 5"
    "$mainMod SHIFT, 6, movetoworkspacesilent, 6"
    "$mainMod SHIFT, 7, movetoworkspacesilent, 7"
    "$mainMod SHIFT, 8, movetoworkspacesilent, 8"
    "$mainMod SHIFT, 9, movetoworkspacesilent, 9"
    "$mainMod SHIFT, 0, movetoworkspacesilent, 10"
    "$mainMod CTRL, c, movetoworkspace, empty"

    "$mainMod, mouse_down, workspace, e-1"
    "$mainMod, mouse_up, workspace, e+1"

    # move / resize
    "$mainMod SHIFT, left, movewindow, l"
    "$mainMod SHIFT, right, movewindow, r"
    "$mainMod SHIFT, up, movewindow, u"
    "$mainMod SHIFT, down, movewindow, d"
    "$mainMod SHIFT, h, movewindow, l"
    "$mainMod SHIFT, j, movewindow, d"
    "$mainMod SHIFT, k, movewindow, u"
    "$mainMod SHIFT, l, movewindow, r"

    "$mainMod CTRL, left, resizeactive, -80 0"
    "$mainMod CTRL, right, resizeactive, 80 0"
    "$mainMod CTRL, up, resizeactive, 0 -80"
    "$mainMod CTRL, down, resizeactive, 0 80"
    "$mainMod CTRL, h, resizeactive, -80 0"
    "$mainMod CTRL, j, resizeactive, 0 80"
    "$mainMod CTRL, k, resizeactive, 0 -80"
    "$mainMod CTRL, l, resizeactive, 80 0"

    "$mainMod ALT, left, moveactive,  -80 0"
    "$mainMod ALT, right, moveactive, 80 0"
    "$mainMod ALT, up, moveactive, 0 -80"
    "$mainMod ALT, down, moveactive, 0 80"
    "$mainMod ALT, h, moveactive,  -80 0"
    "$mainMod ALT, j, moveactive, 0 80"
    "$mainMod ALT, k, moveactive, 0 -80"
    "$mainMod ALT, l, moveactive, 80 0"

    # media
    ",XF86AudioPlay, exec, playerctl play-pause"
    ",XF86AudioNext, exec, playerctl next"
    ",XF86AudioPrev, exec, playerctl previous"
    ",XF86AudioStop, exec, playerctl stop"
  ];

  # Work even when the screen is locked.
  bindl = [
    ",XF86AudioMute, exec, wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"
    ",XF86AudioMicMute, exec, wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"
  ];

  # Repeat when held, work when locked.
  bindle = [
    ",XF86AudioRaiseVolume, exec, wpctl set-volume -l 1.0 @DEFAULT_AUDIO_SINK@ 2%+"
    ",XF86AudioLowerVolume, exec, wpctl set-volume @DEFAULT_AUDIO_SINK@ 2%-"
    "$mainMod, F11, exec, wpctl set-volume -l 1.0 @DEFAULT_AUDIO_SINK@ 2%+"
    "$mainMod, F12, exec, wpctl set-volume @DEFAULT_AUDIO_SINK@ 2%-"
  ];

  bindm = [
    "$mainMod, mouse:272, movewindow"
    "$mainMod, mouse:273, resizewindow"
  ];

  windowrule = [
    # Ignore apps asking to be maximized (kitty does on every new window), so
    # new windows tile or float as the bind says instead of covering the
    # workspace. Hyprland's own default config has the same rule.
    "suppressevent maximize, class:.*"
    "float, class:^(imv)$"
    "float, class:^(org.pulseaudio.pavucontrol)$"
    "size 700 450, class:^(org.pulseaudio.pavucontrol)$"
    "float, title:^(Picture-in-Picture)$"
    "pin, title:^(Picture-in-Picture)$"
    "workspace 1, class:^(zen)$"
    "workspace 3, class:^(org.pwmt.zathura)$"
    "float, title:^(Open File)$"
    "float, title:^(File Upload)$"
    "float, class:^(dialog)$"
    "float, class:^(confirm)$"
    "float, class:^(download)$"
    "float, class:^(error)$"
  ];
}
