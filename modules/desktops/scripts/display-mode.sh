#!/usr/bin/env bash
# Projector / external display (HDMI or DP) mode.
#   display-mode            cycle: extend -> mirror -> external only -> extend
#   display-mode extend     external screen above the laptop
#   display-mode move       extend, and step the external screen clockwise round
#                           the laptop, half a side at a time (SUPER+ALT+P):
#                           up-left -> up-right -> right-up -> right-down ->
#                           down-right -> down-left -> left-down -> left-up -> up-left
#   display-mode up-left|up-right|right-up|...   extend, at that one position
#                           (side first, then which way it is shifted along that side)
#   display-mode up|right|down|left   extend, Hyprland's auto-placement on that side
#   display-mode mirror     external screen shows the laptop screen
#   display-mode external   laptop screen off, external only
# Settings last until the cable is unplugged or Hyprland restarts.

internal="eDP-1"
internal_rule="$internal,1920x1080@144,0x0,1"

# Apply monitor rules ("output,mode,position,scale[,key,value]..."), all at once,
# through the monitor_rule helper the generated Hyprland config defines.
set_monitors() {
  local lua="" rule
  for rule in "$@"; do lua+="monitor_rule(\"$rule\") "; done
  hyprctl eval "$lua"
}

monitors=$(hyprctl monitors all -j)
ext=$(jq -r --arg i "$internal" '[.[] | select(.name != $i)][0].name // empty' <<<"$monitors")

# Mode/scale/colour options for the external screen (the part of the monitor rule
# after the position). Keep in sync with the monitor rules in ../common.nix.
ext_desc=$(jq -r --arg e "$ext" '.[] | select(.name == $e) | .description' <<<"$monitors")
case "$ext_desc" in
  "Samsung Electric Company LS27A800U"*)
    ext_mode="3840x2160@60" ext_opts="1.5,bitdepth,10,cm,hdr,sdrbrightness,1.0,sdrsaturation,1.0" ;;
  *) ext_mode="preferred" ext_opts="1" ;;
esac

if [ -z "$ext" ]; then
  notify-send "Display" "No external display connected"
  exit 0
fi

mode="$1"
if [ -z "$mode" ]; then
  current=$(jq -r --arg i "$internal" --arg e "$ext" '
    (.[] | select(.name == $i)) as $in
    | (.[] | select(.name == $e)) as $ex
    | if $in.disabled then "external"
      elif ($ex.mirrorOf // "none") != "none" then "mirror"
      else "extend" end' <<<"$monitors")
  case "$current" in
    extend) mode=mirror ;;
    mirror) mode=external ;;
    *) mode=extend ;;
  esac
fi

order=(up-left up-right right-up right-down down-right down-left left-down left-up)
state="${XDG_RUNTIME_DIR:-/tmp}/display-mode-position"

# Top-left corner (in the laptop's coordinates) that puts the external screen at
# position $1. "up-left" = above the laptop, pushed as far left as it can go while
# still touching it, i.e. the two screens share their right edge when the external
# one is wider and their left edge when it is narrower.
place() {
  jq -r --arg i "$internal" --arg e "$ext" --arg p "$1" '
    def logical: (if .transform % 2 == 1 then [.height, .width] else [.width, .height] end)
                 as $s | [($s[0] / .scale | floor), ($s[1] / .scale | floor)];
    (.[] | select(.name == $i)) as $in
    | (.[] | select(.name == $e)) as $ex
    | ($in | logical) as [$iw, $ih] | ($ex | logical) as [$ew, $eh]
    | ([0, $iw - $ew] | min) as $xl | ([0, $iw - $ew] | max) as $xr
    | ([0, $ih - $eh] | min) as $yu | ([0, $ih - $eh] | max) as $yd
    | {
        "up-left":    [$xl, -$eh], "up-right":   [$xr, -$eh],
        "down-left":  [$xl, $ih],  "down-right": [$xr, $ih],
        "left-up":    [-$ew, $yu], "left-down":  [-$ew, $yd],
        "right-up":   [$iw, $yu],  "right-down": [$iw, $yd]
      }[$p]
    | "\(.[0] + $in.x)x\(.[1] + $in.y)"' <<<"$monitors"
}

if [ "$mode" = move ]; then
  here=$(jq -r --arg e "$ext" '.[] | select(.name == $e) | "\(.x)x\(.y)"' <<<"$monitors")
  # Where is it now? Trust the last position we set if the screen is still there
  # (two positions coincide when both screens are the same size), else search.
  current=$(cat "$state" 2>/dev/null)
  if [ -z "$current" ] || [ "$(place "$current")" != "$here" ]; then
    current=""
    for p in "${order[@]}"; do
      [ "$(place "$p")" = "$here" ] && current=$p && break
    done
  fi
  mode=${order[0]}
  for n in "${!order[@]}"; do
    [ "${order[$n]}" = "$current" ] && mode=${order[$(((n + 1) % ${#order[@]}))]}
  done
  # Mirrored / laptop off: switch back to a normal extended layout first so the
  # sizes and positions below are real.
  if [ "$(jq -r --arg i "$internal" --arg e "$ext" '(.[] | select(.name == $i) | .disabled)
       or ((.[] | select(.name == $e) | .mirrorOf // "none") != "none")' <<<"$monitors")" = true ]; then
    set_monitors "$internal_rule" "$ext,$ext_mode,auto,$ext_opts" >/dev/null
    sleep 0.3
    monitors=$(hyprctl monitors all -j)
  fi
fi

case "$mode" in
  up-left | up-right | right-up | right-down | down-right | down-left | left-down | left-up)
    pos=$(place "$mode")
    set_monitors "$internal_rule" "$ext,$ext_mode,$pos,$ext_opts"
    echo "$mode" >"$state"
    ;;
  up | right | down | left)
    set_monitors "$internal_rule" "$ext,$ext_mode,auto-$mode,$ext_opts"
    ;;
  mirror)
    set_monitors "$internal_rule" "$ext,$ext_mode,auto,$ext_opts,mirror,$internal"
    ;;
  external)
    set_monitors "$ext,$ext_mode,auto,$ext_opts" "$internal,disable"
    ;;
  *)
    echo "usage: display-mode [extend|mirror|external|move|up|right|down|left|up-left|up-right|...]" >&2
    exit 1
    ;;
esac >/dev/null

# One notification that updates in place, rather than a stack of them.
notify() {
  local idfile="${XDG_RUNTIME_DIR:-/tmp}/display-mode-notification"
  local id
  id=$(notify-send -a Display -i video-display -p -r "$(cat "$idfile" 2>/dev/null || echo 0)" "$@" 2>/dev/null) &&
    echo "$id" >"$idfile"
}

case "$mode" in
  *-*)
    side=${mode%-*} along=${mode#*-}
    case "$side" in
      up) title="Above" where="above the laptop" edge="top" ;;
      down) title="Below" where="below the laptop" edge="bottom" ;;
      left) title="Left" where="to the left of the laptop" edge="left" ;;
      right) title="Right" where="to the right of the laptop" edge="right" ;;
    esac
    notify "$title · shifted $along" \
      "$ext sits $where, shifted $along.
Move the pointer off the laptop's $edge edge to reach it."
    ;;
  up | right | down | left)
    notify "${mode^}" "$ext is extended to the $mode of the laptop."
    ;;
  mirror) notify "Mirror" "$ext shows the laptop screen." ;;
  external) notify "External only" "Laptop screen off; using $ext." ;;
esac
