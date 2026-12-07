{
  config,
  lib,
  pkgs,
  ...
}:
let
  esp = config.boot.loader.efi.efiSysMountPoint;
  # GRUB's own directory on the ESP (NixOS's default bootloader id).
  grubId = "${config.system.nixos.distroName}${lib.replaceStrings [ "/" ] [ "-" ] esp}";

  # A graphical boot menu (a UEFI program, NarkAgni's on GitHub) that starts
  # before GRUB and hands over to it.
  grubMenu = pkgs.stdenv.mkDerivation {
    pname = "grub-menu";
    version = "0.1.7";

    # Fetched by the GitHub repository's id.
    src = pkgs.fetchzip {
      name = "grub-menu-source";
      url = "https://api.github.com/repositories/1449663403/tarball/d2611d915a1c6d071a4a73f65d381f570580b230";
      extension = "tar.gz";
      hash = "sha256-0WvGOud6dFJioV/V8/2r8BIAGZu/zru8YUbT3wCRzfE=";
    };

    # Its folder on the ESP and its config file are built in: point them at
    # grub-menu, away from GRUB's own folder (EFI/${grubId}).
    postPatch = ''
      cp ${./grub-menu/picker.c} src/themes/picker/picker.c
      ln -s "$(basename include/*/)" include/grub-menu
      sed -i 's|^#define FS_BASE_DIR .*|#define FS_BASE_DIR L"\\\\EFI\\\\grub-menu\\\\"|' src/efi/fs.h
      sed -i 's|^#define CONFIG_FILE_NAME .*|#define CONFIG_FILE_NAME "grub-menu.conf"|' src/core/config.h
    '';

    buildInputs = [ pkgs.gnu-efi ];
    # A freestanding EFI program: none of the hardening flags apply.
    hardeningDisable = [ "all" ];

    makeFlags = [
      "EFI_INC=${pkgs.gnu-efi}/include/efi"
      "CRT0=${pkgs.gnu-efi}/lib/crt0-efi-x86_64.o"
      "LDS=${pkgs.gnu-efi}/lib/elf_x86_64_efi.lds"
      "LIBDIR=${pkgs.gnu-efi}/lib/"
    ];

    installPhase = ''
      mkdir -p $out/fonts $out/logos
      cp build/*.efi $out/grub-menu.efi
      cp assets/logos/nixos.png $out/logos/
      # The system font (TrueType, as the menu needs).
      fonts=${pkgs.maple-mono.NF}/share/fonts/truetype
      cp $fonts/MapleMono-NF-Light.ttf $out/fonts/light.ttf
      cp $fonts/MapleMono-NF-Regular.ttf $out/fonts/regular.ttf
      cp $fonts/MapleMono-NF-Bold.ttf $out/fonts/bold.ttf
      cp $fonts/MapleMono-NF-Regular.ttf $out/fonts/mono.ttf
    '';

    meta.license = lib.licenses.gpl3Plus;
  };

  path = lib.makeBinPath [
    pkgs.coreutils
    pkgs.efibootmgr
    pkgs.gnugrep
    pkgs.gnused
    pkgs.util-linux
  ];

  # Runs as root after GRUB is installed. Never fails the rebuild: any problem
  # is printed and GRUB carries on as the boot loader.
  install = pkgs.writeShellScript "grub-menu-install" ''
    set -u
    export PATH=${path}
    dir=${esp}/EFI/grub-menu

    mkdir -p "$dir/linux/nixos" "$dir/fonts" "$dir/logos"
    cp -f ${grubMenu}/grub-menu.efi "$dir/grub-menu.efi.new" && mv -f "$dir/grub-menu.efi.new" "$dir/grub-menu.efi"
    cp -f ${grubMenu}/fonts/* "$dir/fonts/"
    cp -f ${grubMenu}/logos/* "$dir/logos/"

    # The current generation (GRUB's default "NixOS" entry): kernel and initrd
    # copied to the ESP, swapped in only once both are complete.
    sys=$(readlink -f /nix/var/nix/profiles/system)
    cp -f "$sys/kernel" "$dir/linux/nixos/vmlinuz.new"
    cp -f "$sys/initrd" "$dir/linux/nixos/initrd.new"
    sync
    mv -f "$dir/linux/nixos/vmlinuz.new" "$dir/linux/nixos/vmlinuz"
    mv -f "$dir/linux/nixos/initrd.new" "$dir/linux/nixos/initrd.img"
    version=$(ls "$sys/kernel-modules/lib/modules" 2>/dev/null | head -n1)
    cmdline="init=$sys/init $(cat "$sys/kernel-params")"

    {
      echo "# Written on every rebuild by modules/core/grub-menu.nix."
      echo "Linux $version|nixos|\\EFI\\grub-menu\\linux\\nixos\\vmlinuz|\\EFI\\grub-menu\\linux\\nixos\\initrd.img|$cmdline"
    } > "$dir/nixos.kernels"

    cat > "$dir/grub-menu.conf" <<EOF
    # Written on every rebuild by modules/core/grub-menu.nix.
    theme picker-wheel
    timeout 3
    default 0
    autodetect no
    edit yes
    utc_offset $(date +%z)

    font_light fonts/light.ttf
    font_regular fonts/regular.ttf
    font_bold fonts/bold.ttf
    font_mono fonts/mono.ttf

    entry NixOS                      | \\EFI\\${grubId}\\grubx64.efi | logos/nixos.png | | nixos | #7ebae4
    entry NixOS (all configurations) | \\EFI\\${grubId}\\grubx64.efi | logos/nixos.png | |       | #7ebae4
    EOF

    ${firstInOrder}
  '';

  # Puts the GRUB Menu's firmware entry first in the boot order (GRUB right after
  # it), creating the entry if missing, and says what the order ended up as.
  # Run by the install hook and again on every boot, because some firmware
  # moves its own pick (GRUB) back to the front at power-on.
  firstInOrder = pkgs.writeShellScript "grub-menu-first" ''
    set -u
    export PATH=${path}
    entry() {
      efibootmgr | sed -n 's/^Boot\([0-9A-Fa-f]\{4\}\)\*\{0,1\} GRUB Menu.*/\1/p' | head -n1
    }
    num=$(entry)
    if [ -z "$num" ]; then
      [ -f ${esp}/EFI/grub-menu/grub-menu.efi ] || { echo "grub-menu: not installed on the ESP yet" >&2; exit 1; }
      # The vfat mount only: with an automounted ESP, findmnt also lists
      # the autofs mount ("systemd-1").
      src=$(findmnt -t vfat -no SOURCE ${esp} | head -n1)
      disk=/dev/$(lsblk -no PKNAME "$src" | head -n1)
      part=$(cat /sys/class/block/$(basename "$src")/partition)
      efibootmgr --quiet --create --disk "$disk" --part "$part" --label 'GRUB Menu' \
        --loader '\EFI\grub-menu\grub-menu.efi' || exit 1
      num=$(entry)
    fi
    [ -n "$num" ] || { echo "grub-menu: could not find or create the firmware entry" >&2; exit 1; }
    order=$(efibootmgr | sed -n 's/^BootOrder: //p')
    case "$order" in
      "$num"|"$num",*) ;;
      *)
        rest=$(echo "$order" | tr ',' '\n' | grep -vix "$num" | paste -sd, -)
        efibootmgr --quiet --bootorder "$num''${rest:+,$rest}" || exit 1
        ;;
    esac
    order=$(efibootmgr | sed -n 's/^BootOrder: //p')
    case "$order" in
      "$num"|"$num",*) echo "grub-menu: boot menu is first in the boot order ($order)" ;;
      *) echo "grub-menu: the firmware kept its own boot order ($order)" >&2; exit 1 ;;
    esac
  '';
in
{
  # Again at every boot, in case the firmware put GRUB back in front.
  systemd.services.grub-menu-boot-order = {
    description = "Keep the GRUB Menu first in the firmware boot order";
    wantedBy = [ "multi-user.target" ];
    unitConfig.ConditionPathExists = "${esp}/EFI/grub-menu/grub-menu.efi";
    serviceConfig = {
      Type = "oneshot";
      ExecStart = firstInOrder;
    };
  };

  boot.loader.grub.extraInstallCommands = ''
    ${install} || echo "warning: could not set up the GRUB Menu; GRUB stays the boot loader" >&2
  '';
}
