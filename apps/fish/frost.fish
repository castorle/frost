# frost : config fish (installée par install.sh, étape Terminal) dans
# ~/.config/fish/conf.d/frost.fish. Lue avant config.fish, qui reste à toi (conda,
# PATH, alias…) et peut redéfinir ce qui suit.
if status is-interactive
    # Pas de message d'accueil (ni fastfetch) à l'ouverture d'un terminal. Défini comme
    # fonction : prend le pas sur un fish_greeting laissé par un autre rice dans functions/
    function fish_greeting
    end

    # Prompt starship en pastilles (~/.config/starship.toml)
    function starship_transient_prompt_func
        starship module character
    end
    if test "$TERM" != "linux"
        starship init fish | source
        enable_transience
    end

    # kitty n'efface pas tout seul l'historique visible
    alias clear "printf '\033[2J\033[3J\033[1;1H'"
    alias celar "printf '\033[2J\033[3J\033[1;1H'"
    alias claer "printf '\033[2J\033[3J\033[1;1H'"
    alias pamcan pacman
    if test "$TERM" != "linux"
        alias ls 'eza --icons=auto'
    end
    if test "$TERM" = "xterm-kitty"
        alias ssh 'kitten ssh'
    end
end
