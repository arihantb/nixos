#!/usr/bin/env bash
# Sets up cfdvs, the lean projects machine (SSH, LaTeX, PDFs, C/C++, Python),
# from the cfdvs branch of this repo. The laptop's configuration lives on the
# nixos branch.
#
# On a fresh NixOS install, as your normal user (not root):
#   sudo mkdir /nixos && sudo chown "$USER" /nixos
#   nix-shell -p git --run "git clone -b cfdvs https://github.com/arihantb/nixos.git /nixos"
#   cd /nixos && ./install.sh
# It writes hosts/<hostname>/ for this machine (its hardware config and screens)
# and builds the system. Push changes to this machine's config to the cfdvs
# branch.
#
# Options (each one skips its question):
#   --hostname NAME      machine name (also the folder in hosts/), default cfdvs
#   --username NAME      your user, default arihant
#   -h, --help           show this help

set -euo pipefail

# NixOS release every machine is installed with (system.stateVersion).
STATE_VERSION="27.05"

# This machine and its branch. The config expects the repo at /nixos (nh and
# /etc/nixos/flake.nix point there).
DEFAULT_HOSTNAME="cfdvs"
DEFAULT_USERNAME="arihant"
BRANCH="cfdvs"
REPO_DIR="/nixos"

cd "$(dirname "$(readlink -f "$0")")"

NORMAL=$(tput sgr0 2>/dev/null || true)
RED=$(tput setaf 1 2>/dev/null || true)
GREEN=$(tput setaf 2 2>/dev/null || true)
YELLOW=$(tput setaf 3 2>/dev/null || true)
BLUE=$(tput setaf 4 2>/dev/null || true)
MAGENTA=$(tput setaf 5 2>/dev/null || true)
CYAN=$(tput setaf 6 2>/dev/null || true)

trap 'echo -e "\n${RED}Stopped.${NORMAL} Nothing was built; run ./install.sh again to start over."; exit 1' INT

die() {
    echo -e "${RED}Error:${NORMAL} $*" >&2
    exit 1
}

# ask "question" default -> answer in $REPLY
ask() {
    echo -en "$1 [${YELLOW}$2${NORMAL}]: "
    read -r REPLY
    REPLY=${REPLY:-$2}
}

# yes_no "question" y|n
yes_no() {
    local hint="y/N"
    [[ $2 == y ]] && hint="Y/n"
    echo -en "$1 [${hint}]: "
    read -r REPLY
    REPLY=${REPLY:-$2}
    [[ $REPLY =~ ^[Yy]([Ee][Ss])?$ ]]
}

opt_hostname=""
opt_username=""
while [[ $# -gt 0 ]]; do
    case "$1" in
        --hostname) opt_hostname=${2:?}; shift 2 ;;
        --username) opt_username=${2:?}; shift 2 ;;
        -h | --help) sed -n '2,/^$/s/^# \{0,1\}//p' "$0"; exit 0 ;;
        *) die "unknown option $1 (see ./install.sh --help)" ;;
    esac
done

print_header() {
    echo -E "$CYAN
     _   _ _       ___        ___           _        _ _
    | \ | (_)_  __/ _ \ ___  |_ _|_ __  ___| |_ __ _| | | ___ _ __
    |  \| | \ \/ / | | / __|  | || '_ \/ __| __/ _' | | |/ _ \ '__|
    | |\  | |>  <| |_| \__ \  | || | | \__ \ || (_| | | |  __/ |
    |_| \_|_/_/\_\\\\___/|___/ |___|_| |_|___/\__\__,_|_|_|\___|_|

                  $BLUE https://github.com/arihantb $NORMAL
    "
}

checks() {
    [[ $EUID -ne 0 ]] || die "run this as your normal user, not root: ./install.sh"
    [[ -e /etc/NIXOS ]] || die "this is not a NixOS system."
    command -v git >/dev/null || die "git is missing. Get it for this shell with: nix-shell -p git"
    [[ -d /sys/firmware/efi ]] || die "this machine did not start in UEFI mode; this configuration uses an EFI boot loader."
    git rev-parse --is-inside-work-tree >/dev/null 2>&1 || die "run this from inside the cloned git repo."
    [[ "$(pwd -P)" == "$REPO_DIR" ]] || die "the repo must be at $REPO_DIR (it is at $(pwd -P)). Clone it there:
    sudo mkdir $REPO_DIR && sudo chown \"\$USER\" $REPO_DIR
    git clone -b $BRANCH https://github.com/arihantb/nixos.git $REPO_DIR"

    local branch
    branch=$(git branch --show-current)
    if [[ $branch != "$BRANCH" ]]; then
        echo -e "${YELLOW}This repo is on branch \"${branch:-detached}\"${NORMAL}; this machine's config is on ${MAGENTA}$BRANCH${NORMAL}."
        yes_no "Switch to $BRANCH?" y || die "run this on the $BRANCH branch."
        git checkout "$BRANCH" || die "could not switch to $BRANCH (commit or stash your changes first)."
    fi
}

# Root filesystem UUID in a hardware-configuration.nix, to tell machines apart.
root_uuid() {
    grep -A2 'fileSystems."/" =' "$1" 2>/dev/null | sed -n 's|.*by-uuid/\([^"]*\)".*|\1|p' | head -n1
}

current_root_uuid() {
    findmnt -n -o UUID /
}

get_names() {
    username=${opt_username}
    if [[ -z $username ]]; then
        ask "Your ${GREEN}username${NORMAL}" "$DEFAULT_USERNAME"
        username=$REPLY
    fi
    [[ $username =~ ^[a-z_][a-z0-9_-]*$ ]] || die "\"$username\" is not a valid username."

    while true; do
        hostname=${opt_hostname}
        if [[ -z $hostname ]]; then
            ask "This machine's ${GREEN}hostname${NORMAL} (each machine needs its own)" "$DEFAULT_HOSTNAME"
            hostname=$REPLY
        fi
        [[ $hostname =~ ^[a-zA-Z0-9][a-zA-Z0-9-]*$ ]] || die "\"$hostname\" is not a valid hostname (letters, digits and -)."
        host_dir="hosts/$hostname"

        if [[ ! -e $host_dir/host.nix ]]; then
            new_host=1
            break
        fi

        # The name is taken: this same machine (run again) or another one?
        if [[ "$(root_uuid "$host_dir/hardware-configuration.nix")" == "$(current_root_uuid)" ]]; then
            new_host=0
            echo -e "${GREEN}$host_dir${NORMAL} is this machine; keeping its hardware settings."
            break
        fi
        echo -e "${RED}$host_dir is another machine${NORMAL} (its disks are not this machine's). Pick a different hostname."
        [[ -z $opt_hostname ]] || exit 1
    done
}

detect_esp() {
    if [[ "$(findmnt -n -o FSTYPE /boot/efi 2>/dev/null)" == vfat ]]; then
        esp=/boot/efi
    elif [[ "$(findmnt -n -o FSTYPE /boot 2>/dev/null)" == vfat ]]; then
        esp=/boot
    else
        die "no EFI system partition is mounted at /boot or /boot/efi."
    fi
}

write_host() {
    mkdir -p "$host_dir"

    if [[ $new_host -eq 1 ]]; then
        echo -e "\nCreating ${MAGENTA}$host_dir/${NORMAL}"
        if [[ -f /etc/nixos/hardware-configuration.nix ]]; then
            cp /etc/nixos/hardware-configuration.nix "$host_dir/hardware-configuration.nix"
            sed -i "s|/etc/nixos/configuration.nix|/nixos/$host_dir/configuration.nix|" "$host_dir/hardware-configuration.nix"
        else
            nixos-generate-config --show-hardware-config >"$host_dir/hardware-configuration.nix"
            sed -i "s|/etc/nixos/configuration.nix|/nixos/$host_dir/configuration.nix|" "$host_dir/hardware-configuration.nix"
        fi
        cp hosts/default.nix "$host_dir/configuration.nix"
    fi

    cat >"$host_dir/host.nix" <<EOF
# What is different on this machine. Written by ./install.sh; edit and rebuild
# to change it.
{
  username = "$username";

  # Screens, as Hyprland monitor rules: "output,mode,position,scale". `desc:`
  # matches one physical screen whichever port it is on (\`hyprctl monitors\`).
  # Screens not listed get their preferred mode, placed automatically.
  monitors = [
  ];

  # Where the EFI system partition is mounted (see hardware-configuration.nix).
  esp = "$esp";

  # NixOS release this machine was installed with.
  stateVersion = "$STATE_VERSION";
}
EOF

    # Flakes only see files git knows about.
    git add "$host_dir"
}

create_swap() {
    # modules/core/swap.nix uses /var/swap/swapfile (behind zram).
    if [[ -f /var/swap/swapfile ]]; then return; fi
    echo -e "\nCreating an 8 GiB swap file at ${MAGENTA}/var/swap/swapfile${NORMAL}"
    sudo mkdir -p /var/swap
    sudo fallocate -l 8G /var/swap/swapfile
    sudo chmod 600 /var/swap/swapfile
    sudo mkswap /var/swap/swapfile >/dev/null
}

create_directories() {
    mkdir -p ~/Music ~/Documents
}

build() {
    echo -e "\n${GREEN}Build options${NORMAL} (press Enter for the defaults; use fewer if the machine has little RAM)"
    local max_cores
    max_cores=$(nproc --all)
    ask "  CPU cores per build job (1-$max_cores, 0 = all)" 0
    cores=$REPLY
    [[ $cores =~ ^[0-9]+$ && $cores -le $max_cores ]] || die "\"$cores\" is not a number from 0 to $max_cores."
    ask "  Build jobs at once (1-8, auto = one per core)" auto
    max_jobs=$REPLY
    [[ $max_jobs == auto || $max_jobs =~ ^[1-8]$ ]] || die "\"$max_jobs\" is not auto or a number from 1 to 8."

    echo
    yes_no "Build and install ${YELLOW}$hostname${NORMAL} now?" y || exit 0

    echo -e "\n${GREEN}Building the system...${NORMAL} (the first time takes a while)\n"
    # A fresh install has flakes off and doesn't know Hyprland's binary cache yet.
    sudo env NIX_CONFIG="experimental-features = nix-command flakes
extra-substituters = https://hyprland.cachix.org
extra-trusted-public-keys = hyprland.cachix.org-1:a7pgxzMz7+chwVL3/pzj6jIBMioiJM7ypFP8PwtkuGc=" \
        nixos-rebuild boot --flake ".#$hostname" --cores "$cores" --max-jobs "$max_jobs"
}

finish() {
    echo -e "\n${GREEN}Done!${NORMAL} The new system starts after a reboot."
    if [[ $new_host -eq 1 ]]; then
        echo -e "To keep this machine in the repo, commit and push ${MAGENTA}$host_dir/${NORMAL} to ${MAGENTA}$BRANCH${NORMAL}:"
        echo -e "    git commit -m \"Add $hostname\" && git push origin $BRANCH"
    fi
    echo -e "Later rebuilds: ${YELLOW}nh os switch${NORMAL} (or ${YELLOW}sudo nixos-rebuild switch --flake $REPO_DIR${NORMAL})"
    echo -e "Push config changes to the ${MAGENTA}$BRANCH${NORMAL} branch: ${YELLOW}git push origin $BRANCH${NORMAL}"
    echo
    if yes_no "Reboot now?" y; then systemctl reboot; fi
}

main() {
    print_header
    checks
    get_names
    detect_esp
    write_host
    create_directories
    create_swap
    build
    finish
}

main
