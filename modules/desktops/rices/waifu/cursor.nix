# A cursor that is just a dot: a deep plum point with a thin light rim, so it
# stands out on the pink buttons (dark on light) and on the night panels and
# wallpaper (the rim) alike. Links get a ring around the dot, text a slim
# caret, busy a spinning arc; everything else stays a dot. Drawn at build time,
# so nothing to download.
{ pkgs }:
let
  sizes = [
    24
    32
    48
    64
  ];

  # Cursor names (and their usual aliases) for each shape; anything not listed
  # links to the plain dot.
  shapes = {
    dot = [
      "default"
      "left_ptr"
      "arrow"
      "top_left_arrow"
      "context-menu"
      "help"
      "question_arrow"
      "whats_this"
      "copy"
      "alias"
      "dnd-copy"
      "dnd-link"
      "dnd-ask"
      "dnd-none"
      "cell"
      "plus"
      "zoom-in"
      "zoom-out"
      "vertical-text"
      "wayland-cursor"
      "center_ptr"
      "right_ptr"
      "draft"
      "pencil"
      "X_cursor"
      "pirate"
    ];
    ring = [
      "pointer"
      "hand"
      "hand1"
      "hand2"
      "pointing_hand"
      "openhand"
      "grab"
      "move"
      "all-scroll"
      "fleur"
      "size_all"
      "dnd-move"
      "n-resize"
      "s-resize"
      "e-resize"
      "w-resize"
      "ne-resize"
      "nw-resize"
      "se-resize"
      "sw-resize"
      "ns-resize"
      "ew-resize"
      "nesw-resize"
      "nwse-resize"
      "col-resize"
      "row-resize"
      "sb_h_double_arrow"
      "sb_v_double_arrow"
      "h_double_arrow"
      "v_double_arrow"
      "size_hor"
      "size_ver"
      "size_bdiag"
      "size_fdiag"
      "top_side"
      "bottom_side"
      "left_side"
      "right_side"
      "top_left_corner"
      "top_right_corner"
      "bottom_left_corner"
      "bottom_right_corner"
      "split_h"
      "split_v"
    ];
    press = [
      "grabbing"
      "closedhand"
      "dnd-none"
    ];
    caret = [
      "text"
      "xterm"
      "ibeam"
    ];
    cross = [
      "crosshair"
      "cross"
      "tcross"
      "cross_reverse"
      "diamond_cross"
    ];
    nope = [
      "not-allowed"
      "no-drop"
      "dnd-no-drop"
      "crossed_circle"
      "forbidden"
      "circle"
    ];
    busy = [
      "wait"
      "watch"
      "progress"
      "left_ptr_watch"
      "half-busy"
    ];
  };
in
pkgs.runCommand "waifu-dot-cursors"
  {
    nativeBuildInputs = [
      pkgs.imagemagick
      pkgs.xcursorgen
      pkgs.bc
    ];
  }
  ''
    work=$PWD/work
    mkdir -p $work
    theme=$out/share/icons/waifu-dot
    mkdir -p $theme/cursors

    plum='#7b1fa2'
    deep='#4a0e6b'
    rim='#fff0fa'
    urgent='#c2185b'

    # draw <shape> <size> <out.png> [frame]
    draw() {
      shape=$1; s=$2; out=$3; frame=''${4:-0}
      c=$(echo "$s / 2" | bc -l)
      case $shape in
        dot|nope|press)
          r=$(echo "$s * 0.11" | bc -l)
          [ $shape = press ] && r=$(echo "$s * 0.09" | bc -l)
          w=$(echo "$s / 24 + 0.6" | bc -l)
          fill=$plum; [ $shape = nope ] && fill=$urgent; [ $shape = press ] && fill=$deep
          magick -size ''${s}x''${s} xc:none \
            -fill $rim -draw "circle $c,$c $(echo "$c+$r+$w" | bc -l),$c" \
            -fill $fill -draw "circle $c,$c $(echo "$c+$r" | bc -l),$c" "$out"
          ;;
        ring)
          r=$(echo "$s * 0.08" | bc -l)
          R=$(echo "$s * 0.27" | bc -l)
          w=$(echo "$s / 16" | bc -l)
          e=$(echo "$s / 24 + 0.6" | bc -l)
          magick -size ''${s}x''${s} xc:none \
            -fill none -stroke $rim -strokewidth $(echo "$w + 2 * $e" | bc -l) -draw "circle $c,$c $(echo "$c+$R" | bc -l),$c" \
            -stroke $plum -strokewidth $w -draw "circle $c,$c $(echo "$c+$R" | bc -l),$c" \
            -stroke none -fill $rim -draw "circle $c,$c $(echo "$c+$r+$e" | bc -l),$c" \
            -fill $plum -draw "circle $c,$c $(echo "$c+$r" | bc -l),$c" "$out"
          ;;
        caret)
          h=$(echo "$s * 0.3" | bc -l)
          w=$(echo "$s * 0.045 + 0.5" | bc -l)
          e=$(echo "$s / 32 + 0.6" | bc -l)
          magick -size ''${s}x''${s} xc:none \
            -fill $rim -draw "roundrectangle $(echo "$c-$w-$e" | bc -l),$(echo "$c-$h-$e" | bc -l) $(echo "$c+$w+$e" | bc -l),$(echo "$c+$h+$e" | bc -l) $w,$w" \
            -fill $plum -draw "roundrectangle $(echo "$c-$w" | bc -l),$(echo "$c-$h" | bc -l) $(echo "$c+$w" | bc -l),$(echo "$c+$h" | bc -l) $w,$w" "$out"
          ;;
        cross)
          a=$(echo "$s * 0.26" | bc -l)
          w=$(echo "$s / 16 + 0.5" | bc -l)
          e=$(echo "$s / 24 + 0.6" | bc -l)
          r=$(echo "$s * 0.05" | bc -l)
          magick -size ''${s}x''${s} xc:none \
            -stroke $rim -strokewidth $(echo "$w + 2 * $e" | bc -l) -draw "line $(echo "$c-$a" | bc -l),$c $(echo "$c+$a" | bc -l),$c" -draw "line $c,$(echo "$c-$a" | bc -l) $c,$(echo "$c+$a" | bc -l)" \
            -stroke $plum -strokewidth $w -draw "line $(echo "$c-$a" | bc -l),$c $(echo "$c+$a" | bc -l),$c" -draw "line $c,$(echo "$c-$a" | bc -l) $c,$(echo "$c+$a" | bc -l)" \
            -stroke none -fill $plum -draw "circle $c,$c $(echo "$c+$r" | bc -l),$c" "$out"
          ;;
        busy)
          # The dot with an arc running round it, one frame per step.
          r=$(echo "$s * 0.09" | bc -l)
          R=$(echo "$s * 0.27" | bc -l)
          w=$(echo "$s / 14" | bc -l)
          e=$(echo "$s / 24 + 0.6" | bc -l)
          start=$((frame * 45))
          magick -size ''${s}x''${s} xc:none \
            -fill none -stroke 'rgba(255,240,250,0.55)' -strokewidth $w -draw "circle $c,$c $(echo "$c+$R" | bc -l),$c" \
            -stroke $plum -strokewidth $w -draw "arc $(echo "$c-$R" | bc -l),$(echo "$c-$R" | bc -l) $(echo "$c+$R" | bc -l),$(echo "$c+$R" | bc -l) $start,$((start + 110))" \
            -stroke none -fill $rim -draw "circle $c,$c $(echo "$c+$r+$e" | bc -l),$c" \
            -fill $plum -draw "circle $c,$c $(echo "$c+$r" | bc -l),$c" "$out"
          ;;
      esac
    }

    for shape in dot ring press caret cross nope busy; do
      : > $work/$shape.cfg
      for s in ${toString sizes}; do
        hot=$((s / 2))
        if [ $shape = busy ]; then
          for f in 0 1 2 3 4 5 6 7; do
            draw busy $s $work/busy-$s-$f.png $f
            echo "$s $hot $hot $work/busy-$s-$f.png 70" >> $work/busy.cfg
          done
        else
          draw $shape $s $work/$shape-$s.png
          echo "$s $hot $hot $work/$shape-$s.png" >> $work/$shape.cfg
        fi
      done
      xcursorgen $work/$shape.cfg $theme/cursors/$shape
    done

    ${pkgs.lib.concatStrings (
      pkgs.lib.mapAttrsToList (
        shape: names:
        pkgs.lib.concatMapStrings (n: ''
          [ -e $theme/cursors/${n} ] || ln -s ${shape} $theme/cursors/${n}
        '') names
      ) shapes
    )}

    cat > $theme/index.theme <<EOF
    [Icon Theme]
    Name=waifu-dot
    Comment=A plum dot with a light rim
    EOF
  ''
