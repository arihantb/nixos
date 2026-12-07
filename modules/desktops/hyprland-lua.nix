# Hyprland settings (the attrset each desktop declares, in the old hyprland.conf
# shape) turned into the Lua config Hyprland reads since 0.57:
#
#   general, input, misc, …   -> hl.config({ … })   ("col.x" keys become col = { x })
#   monitor                    -> monitor_rule("output,mode,position,scale,…")
#   exec-once                  -> run once at start (hyprland.start event)
#   bind, bindl, bindle, …     -> hl.bind("MODS + key", hl.dsp.…, { flags, description })
#   windowrule, layerrule      -> hl.window_rule / hl.layer_rule
#   animations.bezier/animation -> hl.curve / hl.animation
#
# Every bind and rule is translated here, at evaluation time: an old dispatcher
# or rule this file does not know stops the build instead of failing at login.
{ lib }:
let
  inherit (lib)
    concatMapStringsSep
    concatStringsSep
    filter
    hasPrefix
    head
    removePrefix
    splitString
    tail
    trim
    ;
  toLua = lib.generators.toLua { };
  inline = lib.generators.toLua { multiline = false; };

  words = s: filter (w: w != "") (splitString " " s);
  # "a, b, c" -> [ "a" "b" "c" ], at most n fields (the last keeps its commas).
  fields =
    n: s:
    let
      parts = splitString "," s;
    in
    map trim (
      lib.take (n - 1) parts
      ++ lib.optional (lib.length parts >= n) (concatStringsSep "," (lib.drop (n - 1) parts))
    );
  isInt = s: builtins.match "-?[0-9]+" s != null;
  isNum = s: builtins.match "-?[0-9]+(\\.[0-9]+)?" s != null;
  num = s: if isInt s then lib.toInt s else builtins.fromJSON s;
  # Workspace ids stay numbers; "e+1", "empty", "special:x" stay strings.
  ws = s: if isInt s then lib.toInt s else s;
  directions = {
    l = "left";
    r = "right";
    u = "up";
    d = "down";
  };
  fail = what: line: throw "hyprland-lua: unsupported ${what}: \"${line}\"";

  # ---- Settings (hl.config) ----

  # "rgb(a) rgb(b) 45deg" -> { colors = [ … ]; angle = 45; }; one colour stays a string.
  colour =
    v:
    let
      ws' = words v;
      last = lib.last ws';
      angle = lib.removeSuffix "deg" last;
      colours = if lib.hasSuffix "deg" last then lib.init ws' else ws';
    in
    if !(builtins.isString v) || lib.length ws' < 2 then
      v
    else
      { colors = colours; } // lib.optionalAttrs (lib.hasSuffix "deg" last) { angle = num angle; };

  # { "col.active_border" = …; } -> { col.active_border = …; }, at every level.
  settings =
    attrs:
    let
      plain = lib.filterAttrs (k: _: !(hasPrefix "col." k)) attrs;
      cols = lib.mapAttrs' (k: v: lib.nameValuePair (removePrefix "col." k) (colour v)) (
        lib.filterAttrs (k: _: hasPrefix "col." k) attrs
      );
    in
    lib.mapAttrs (_: v: if builtins.isAttrs v then settings v else v) plain
    // lib.optionalAttrs (cols != { }) { col = cols; };

  # ---- Binds ----

  # "[float; size 1111 700] kitty" -> exec_cmd("kitty", { float = true, size = "1111 700" })
  exec =
    arg:
    let
      m = builtins.match "\\[([^]]*)][[:space:]]*(.*)" arg;
      rule =
        r:
        let
          w = words r;
        in
        lib.nameValuePair (head w) (if lib.length w == 1 then true else concatStringsSep " " (tail w));
      rules = lib.listToAttrs (map rule (filter (r: r != "") (map trim (splitString ";" (head m)))));
    in
    if m == null then
      "hl.dsp.exec_cmd(${inline arg})"
    else
      "hl.dsp.exec_cmd(${inline (lib.elemAt m 1)}, ${inline rules})";

  xy =
    arg:
    let
      w = words arg;
    in
    {
      x = num (head w);
      y = num (lib.elemAt w 1);
      relative = true;
    };

  dispatcher =
    line: name: arg:
    let
      call = f: a: "hl.dsp.${f}(${if a == null then "" else inline a})";
    in
    {
      exec = exec arg;
      killactive = call "window.close" null;
      fullscreen = call "window.fullscreen" { mode = if arg == "1" then "maximized" else "fullscreen"; };
      togglefloating = call "window.float" null;
      pseudo = call "window.pseudo" null;
      centerwindow = call "window.center" null;
      togglesplit = call "layout" "togglesplit";
      togglegroup = call "group.toggle" null;
      movefocus = call "focus" { direction = directions.${arg}; };
      focuswindow = call "focus" { window = arg; };
      workspace = call "focus" { workspace = ws arg; };
      movetoworkspace = call "window.move" { workspace = ws arg; };
      movetoworkspacesilent = call "window.move" {
        workspace = ws arg;
        follow = false;
      };
      movewindow = call "window.move" { direction = directions.${arg}; };
      resizeactive = call "window.resize" (xy arg);
      moveactive = call "window.move" (xy arg);
      togglespecialworkspace = call "workspace.toggle_special" arg;
    }
    .${name} or (fail "dispatcher" line);

  # Mouse binds (bindm) take the drag / resize actions themselves.
  mouseDispatcher =
    line: name:
    {
      movewindow = "hl.dsp.window.drag()";
      resizewindow = "hl.dsp.window.resize()";
    }
    .${name} or (fail "mouse bind" line);

  flagsOf = {
    bind = { };
    bindl.locked = true;
    binde.repeating = true;
    bindle = {
      locked = true;
      repeating = true;
    };
    bindn.non_consuming = true;
    bindm.mouse = true;
  };

  # Modifiers in a fixed order and single letters upper-case, as the keybind
  # lists (`show-keybinds`, the waifu launcher) spell them.
  modOrder = [
    "SUPER"
    "CTRL"
    "ALT"
    "SHIFT"
  ];
  keysOf =
    vars: mods: key:
    let
      given = map lib.toUpper (
        words (lib.replaceStrings (lib.attrNames vars) (lib.attrValues vars) mods)
      );
      known = filter (m: lib.elem m given) modOrder;
      unknown = lib.subtractLists modOrder given;
      k = if lib.stringLength key == 1 then lib.toUpper key else key;
    in
    concatStringsSep " + " (known ++ unknown ++ [ k ]);

  bindLine =
    vars: kind: line:
    let
      f = fields 4 line;
      keys = keysOf vars (lib.elemAt f 0) (lib.elemAt f 1);
      name = lib.elemAt f 2;
      arg = if lib.length f > 3 then lib.elemAt f 3 else "";
      dsp = if kind == "bindm" then mouseDispatcher line name else dispatcher line name arg;
      description =
        if kind == "bindm" then
          name
        else if name == "exec" then
          arg
        else
          trim "${name} ${arg}";
      opts = flagsOf.${kind} // {
        description = trim description;
      };
    in
    if lib.length f < 3 then fail "bind" line else "bind(${inline keys}, ${dsp}, ${inline opts})";

  # ---- Rules ----

  # Old effect names that changed; anything else keeps its name.
  effectNames = {
    idleinhibit = "idle_inhibit";
    noanim = "no_anim";
    ignorezero = "ignore_alpha";
    ignorealpha = "ignore_alpha";
    noblur = "no_blur";
    noshadow = "no_shadow";
    nofocus = "no_focus";
    suppressevent = "suppress_event";
  };
  effect =
    text:
    let
      w = words text;
      name = effectNames.${head w} or (head w);
      rest = concatStringsSep " " (tail w);
      value =
        if head w == "ignorezero" then
          0.0
        else if rest == "" then
          true
        else if isNum rest && name == "ignore_alpha" then
          num rest
        else
          rest;
    in
    {
      ${name} = value;
    };
  boolMatches = [
    "float"
    "fullscreen"
    "pin"
    "xwayland"
    "focus"
    "group"
    "modal"
  ];
  match =
    line: text:
    let
      m = builtins.match "([a-z_]+):(.*)" text;
      key = head m;
      value = lib.elemAt m 1;
    in
    if m == null then
      fail "window rule match" line
    else
      {
        ${key} = if lib.elem key boolMatches then value == "1" || value == "true" else value;
      };

  # Each old rule line is one effect for one match: { match; effects; }.
  windowRule =
    line:
    let
      f = fields 2 line;
      matches = map (match line) (filter (s: s != "") (map trim (splitString "," (lib.elemAt f 1))));
    in
    if lib.length f < 2 then
      fail "window rule" line
    else
      {
        match = lib.foldl' (a: b: a // b) { } matches;
        effects = effect (head f);
      };

  layerRule =
    line:
    let
      f = fields 2 line;
    in
    if lib.length f < 2 then
      fail "layer rule" line
    else
      {
        match.namespace = lib.elemAt f 1;
        effects = effect (head f);
      };

  # Rules with the same match become one rule with all their effects (two rules
  # for one match do not add up: only one of them takes effect), in the order
  # their matches first appear.
  mergeRules =
    fn: rules:
    let
      matches = lib.unique (map (r: r.match) rules);
      effectsOf = m: lib.foldl' (a: r: a // r.effects) { } (filter (r: r.match == m) rules);
    in
    map (m: "${fn}(${inline ({ match = m; } // effectsOf m)})") matches;

  # ---- Animations ----

  curve =
    line:
    let
      f = fields 5 line;
      p = i: num (lib.elemAt f i);
    in
    "hl.curve(${inline (head f)}, ${
      inline {
        type = "bezier";
        points = [
          [
            (p 1)
            (p 2)
          ]
          [
            (p 3)
            (p 4)
          ]
        ];
      }
    })";

  animation =
    line:
    let
      f = fields 5 line;
      on = lib.elemAt f 1 == "1";
    in
    "hl.animation(${
      inline (
        {
          leaf = head f;
          enabled = on;
        }
        // lib.optionalAttrs (on && lib.length f > 2) {
          speed = num (lib.elemAt f 2);
          bezier = lib.elemAt f 3;
        }
        // lib.optionalAttrs (on && lib.length f > 4) { style = lib.elemAt f 4; }
      )
    })";

  # ---- Whole file ----

  handled = [
    "monitor"
    "exec-once"
    "env"
    "windowrule"
    "layerrule"
  ]
  ++ lib.attrNames flagsOf;

  # The runtime helpers: also used by scripts and the waifu shell through
  # `hyprctl eval`, which runs in the same Lua state as this config.
  prelude = ''
    -- Generated from the desktop's Nix settings (modules/desktops/hyprland-lua.nix).

    -- A monitor rule in the one-line form "output,mode,position,scale[,key,value]…",
    -- e.g. monitor_rule("DP-1,3840x2160@60,auto-up,1.5,bitdepth,10,cm,hdr")
    -- or monitor_rule("eDP-1,disable"). Scripts call it with `hyprctl eval`.
    function monitor_rule(line)
      local f = {}
      for part in (line .. ","):gmatch("([^,]*),") do
        f[#f + 1] = part:match("^%s*(.-)%s*$")
      end
      local spec = { output = f[1] }
      if f[2] == "disable" or f[2] == "disabled" then
        spec.disabled = true
      else
        spec.mode, spec.position, spec.scale = f[2], f[3], tonumber(f[4]) or f[4]
        for i = 5, #f - 1, 2 do
          spec[f[i]] = tonumber(f[i + 1]) or f[i + 1]
        end
      end
      hl.monitor(spec)
    end

    -- Each bind's action by its keys ("SUPER + SHIFT + Q"), so a keybind list can
    -- run one: hyprctl dispatch 'bind_dispatcher("SUPER + Q")'.
    local binds = {}
    local function bind(keys, dispatcher, opts)
      binds[keys] = dispatcher
      return hl.bind(keys, dispatcher, opts)
    end
    function bind_dispatcher(keys)
      return binds[keys]
    end
  '';
in
{
  # attrs: the merged Hyprland settings; startup: commands run before exec-once.
  generate =
    {
      attrs,
      startup ? [ ],
    }:
    let
      vars = lib.filterAttrs (k: _: hasPrefix "$" k) attrs;
      rest = lib.filterAttrs (k: _: !(hasPrefix "$" k) && !(lib.elem k handled)) attrs;
      config = settings (
        rest
        // lib.optionalAttrs (rest ? animations) {
          animations = removeAttrs rest.animations [
            "bezier"
            "animation"
          ];
        }
      );
      list = k: attrs.${k} or [ ];
      lines = f: xs: concatMapStringsSep "\n" f xs;
      section = title: body: lib.optionalString (body != "") "\n-- ${title}\n${body}\n";
      binds = lines (x: x) (
        lib.concatMap (kind: map (bindLine vars kind) (list kind)) (lib.attrNames flagsOf)
      );
      envs = lines (
        e:
        let
          f = fields 2 e;
        in
        "hl.env(${inline (head f)}, ${inline (lib.elemAt f 1)})"
      ) (list "env");
      starts = startup ++ list "exec-once";
    in
    prelude
    + section "Monitors" (lines (m: "monitor_rule(${inline m})") (list "monitor"))
    + section "Environment" envs
    + section "Settings" "hl.config(${toLua config})"
    + section "Animations" (
      lines (x: x) (
        map curve (attrs.animations.bezier or [ ]) ++ map animation (attrs.animations.animation or [ ])
      )
    )
    + section "Binds" binds
    + section "Window rules" (
      lines (x: x) (mergeRules "hl.window_rule" (map windowRule (list "windowrule")))
    )
    + section "Layer rules" (
      lines (x: x) (mergeRules "hl.layer_rule" (map layerRule (list "layerrule")))
    )
    + section "Autostart" ''
      hl.on("hyprland.start", function()
      ${lines (c: "  hl.exec_cmd(${inline c})") starts}
      end)'';
}
