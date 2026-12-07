{ pkgs, ... }:
{
  programs = {
    zsh = {
      # Enables the Zsh shell for the user.
      enable = true;

      # Enables shell tab completion.
      enableCompletion = true;

      # Adds real-time command suggestions.
      autosuggestion.enable = true;

      # Highlights commands and syntax as you type.
      syntaxHighlighting.enable = true;

      plugins = [
        {
          # fzf-powered tab completion UI.
          name = "fzf-tab";
          src = "${pkgs.zsh-fzf-tab}/share/fzf-tab";
        }
      ];

      # Overrides default completion init behavior.
      completionInit = ''
        # Load Zsh modules
        # zmodload zsh/zle
        # zmodload zsh/zpty
        # zmodload zsh/complist

        # Initialize colors
        autoload -Uz colors
        colors

        # Initialize completion system
        # autoload -U compinit
        # compinit
        _comp_options+=(globdots)

        # Load edit-command-line for ZLE
        autoload -Uz edit-command-line
        zle -N edit-command-line
        bindkey "^e" edit-command-line

        # General completion behavior
        zstyle ':completion:*' completer _extensions _complete _approximate

        # Use cache
        zstyle ':completion:*' use-cache on
        zstyle ':completion:*' cache-path "$XDG_CACHE_HOME/zsh/.zcompcache"

        # Complete the alias
        zstyle ':completion:*' complete true

        # Autocomplete options
        zstyle ':completion:*' complete-options true

        # Completion matching control
        zstyle ':completion:*' matcher-list 'm:{a-zA-Z}={A-Za-z}' 'r:|[._-]=* r:|=*' 'l:|=* r:|=*'
        zstyle ':completion:*' keep-prefix true

        # Group matches and describe
        zstyle ':completion:*' menu select
        zstyle ':completion:*' list-grouped false
        zstyle ':completion:*' list-separator '''
        zstyle ':completion:*' group-name '''
        zstyle ':completion:*' verbose yes
        zstyle ':completion:*:matches' group 'yes'
        zstyle ':completion:*:warnings' format '%F{red}%B-- No match for: %d --%b%f'
        zstyle ':completion:*:messages' format '%d'
        zstyle ':completion:*:corrections' format '%B%d (errors: %e)%b'
        zstyle ':completion:*:descriptions' format '[%d]'

        # Colors
        zstyle ':completion:*' list-colors ''${(s.:.)LS_COLORS}

        # Directories
        zstyle ':completion:*:*:cd:*' tag-order local-directories directory-stack path-directories
        zstyle ':completion:*:*:cd:*:directory-stack' menu yes select
        zstyle ':completion:*:-tilde-:*' group-order 'named-directories' 'path-directories' 'users' 'expand'
        zstyle ':completion:*:*:-command-:*:*' group-order aliases builtins functions commands
        zstyle ':completion:*' special-dirs true
        zstyle ':completion:*' squeeze-slashes true

        # Sort
        zstyle ':completion:*' sort false
        zstyle ":completion:*:git-checkout:*" sort false
        zstyle ':completion:*' file-sort modification
        zstyle ':completion:*:eza' sort false
        zstyle ':completion:complete:*:options' sort false
        zstyle ':completion:files' sort false

        # fzf-tab
        zstyle ':fzf-tab:*' use-fzf-default-opts yes
        zstyle ':fzf-tab:complete:*:*' fzf-preview 'eza -a --group-directories-first -1 --color=always $realpath'
        zstyle ':fzf-tab:complete:kill:argument-rest' fzf-preview 'ps --pid=$word -o cmd --no-headers -w -w'
        zstyle ':fzf-tab:complete:kill:argument-rest' fzf-flags '--preview-window=down:3:wrap'
        zstyle ':fzf-tab:*' fzf-command fzf
        zstyle ':fzf-tab:*' fzf-pad 4
        zstyle ':fzf-tab:*' fzf-min-height 100
        zstyle ':fzf-tab:*' switch-group ',' '.'
      '';

      # Inject custom Zsh code before plugin and completion init.
      initContent = ''
        DISABLE_AUTO_UPDATE=true
        DISABLE_MAGIC_FUNCTIONS=true

        # kitty calls itself xterm-kitty, a name most servers have no terminfo
        # entry for, so htop, top, less and vim there stop with "unknown
        # terminal type". Over ssh, use xterm-256color, which every server knows.
        ssh() {
          if [[ $TERM == xterm-kitty ]]; then
            TERM=xterm-256color command ssh "$@"
          else
            command ssh "$@"
          fi
        }

        setopt sharehistory
        setopt hist_ignore_space
        setopt hist_ignore_all_dups
        setopt hist_save_no_dups
        setopt hist_ignore_dups
        setopt hist_find_no_dups
        setopt hist_expire_dups_first
        setopt hist_verify

        if [[ -n $WAIFU_SESSION ]] && (( $+commands[starship] )); then
          # The Waifu desktop: rounded powerline prompt (starship, STARSHIP_CONFIG
          # set by the desktop), theme colours, and a fastfetch greeting.
          eval "$(starship init zsh)"

          typeset -gA ZSH_HIGHLIGHT_STYLES
          ZSH_HIGHLIGHT_STYLES[command]='fg=#c3b3ff,bold'
          ZSH_HIGHLIGHT_STYLES[builtin]='fg=#c3b3ff'
          ZSH_HIGHLIGHT_STYLES[alias]='fg=#f4a8df,bold'
          ZSH_HIGHLIGHT_STYLES[function]='fg=#f4a8df'
          ZSH_HIGHLIGHT_STYLES[precommand]='fg=#c3b3ff,italic'
          ZSH_HIGHLIGHT_STYLES[reserved-word]='fg=#ffc3a0'
          ZSH_HIGHLIGHT_STYLES[unknown-token]='fg=#ff7a8e'
          ZSH_HIGHLIGHT_STYLES[path]='fg=#f0f4f8,underline'
          ZSH_HIGHLIGHT_STYLES[globbing]='fg=#ffc3a0'
          ZSH_HIGHLIGHT_STYLES[single-quoted-argument]='fg=#8ce0c4'
          ZSH_HIGHLIGHT_STYLES[double-quoted-argument]='fg=#8ce0c4'
          ZSH_HIGHLIGHT_STYLES[dollar-quoted-argument]='fg=#8ce0c4'
          ZSH_HIGHLIGHT_STYLES[single-hyphen-option]='fg=#a3adba'
          ZSH_HIGHLIGHT_STYLES[double-hyphen-option]='fg=#a3adba'
          ZSH_HIGHLIGHT_STYLES[commandseparator]='fg=#f4a8df'
          ZSH_HIGHLIGHT_STYLES[redirection]='fg=#f4a8df'
          ZSH_HIGHLIGHT_STYLES[comment]='fg=#6b7685,italic'
          ZSH_AUTOSUGGEST_HIGHLIGHT_STYLE='fg=#6b7685'

          export FZF_DEFAULT_OPTS="$FZF_DEFAULT_OPTS --color=bg+:#242d3a,bg:-1,fg:#f0f4f8,fg+:#f0f4f8,hl:#f4a8df,hl+:#f4a8df,border:#3b4555,label:#c3b3ff,prompt:#f4a8df,pointer:#f4a8df,marker:#8ce0c4,spinner:#c3b3ff,info:#a3adba,header:#c3b3ff --border=rounded --prompt='  ' --pointer='❯' --marker='✿'"

        else
          # Minimal, fast prompt: directory, git branch, and a red %# on error.
          autoload -Uz vcs_info
          zstyle ':vcs_info:git:*' formats ' %b'
          setopt prompt_subst
          PROMPT='%F{blue}%~%f''${vcs_info_msg_0_} %(?.%f.%F{red})%#%f '

          # Minimal right-side status line (light grey, "|"-separated, no icons):
          #   exit code (only on failure) | duration (only if >= 2s) | time
          # Shown only on the current line, so scrollback stays clean.
          zmodload zsh/datetime
          setopt transient_rprompt
          preexec() { _cmd_start=$EPOCHREALTIME }
          precmd() {
            local st=$?
            vcs_info
            local -a parts
            (( st )) && parts+=("%F{red}$st%f")
            if [[ -n $_cmd_start ]]; then
              local d=$(( EPOCHREALTIME - _cmd_start ))
              unset _cmd_start
              (( d >= 2 )) && parts+=("$(printf '%.1fs' $d)")
            fi
            parts+=("%D{%H:%M}")
            RPROMPT="''${(j: | :)parts}"
          }
        fi

        # Use fd (https://github.com/sharkdp/fd) for listing path candidates.
        # - The first argument to the function ($1) is the base path to start traversal
        # - See the source code (completion.{bash,zsh}) for the details.
        _fzf_compgen_path() {
          fd --hidden --exclude .git . "$1"
        }

        # Use fd to generate the list for directory completion
        _fzf_compgen_dir() {
          fd --type=d --hidden --exclude .git . "$1"
        }

        # Advanced customization of fzf options via _fzf_comprun function
        # - The first argument to the function is the name of the command.
        # - You should make sure to pass the rest of the arguments to fzf.
        _fzf_comprun() {
          local command=$1
          shift

          case "$command" in
            cd)           fzf --preview 'eza --tree --color=always {} | head -200' "$@" ;;
            ssh)          fzf --preview 'dig {}'                   "$@" ;;
            *)            fzf --preview "$show_file_or_dir_preview" "$@" ;;
          esac
        }

        # Make sure that the terminal is in application mode when zle is active, since
        # only then values from $terminfo are valid
        if (( ''${+terminfo[smkx]} )) && (( ''${+terminfo[rmkx]} )); then
          function zle-line-init() {
            echoti smkx
          }
          function zle-line-finish() {
            echoti rmkx
          }
          zle -N zle-line-init
          zle -N zle-line-finish
        fi
      '';
    };

    zoxide = {
      # A smarter `cd` alternative.
      enable = true;

      # Integrates zoxide directly into Zsh shell.
      enableZshIntegration = true;
    };
  };
}
