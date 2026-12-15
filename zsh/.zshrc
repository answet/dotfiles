# ~/.zshrc — Oh My Zsh + mis archivos en ~/.config/zsh/

ZSHCFG="${XDG_CONFIG_HOME:-$HOME/.config}/zsh"

# Variables de entorno y PATH
[ -f "$ZSHCFG/env.zsh" ] && source "$ZSHCFG/env.zsh"

# Oh My Zsh (https://github.com/ohmyzsh/ohmyzsh/wiki/Themes)
export ZSH="$HOME/.oh-my-zsh"
ZSH_THEME="robbyrussell"
plugins=(git)
[ -f "$ZSH/oh-my-zsh.sh" ] && source "$ZSH/oh-my-zsh.sh"

# fzf: atajos (Ctrl-R, Ctrl-T, Alt-C) y completado
command -v fzf >/dev/null && source <(fzf --zsh)

# Aliases (van después de Oh My Zsh para pisar los suyos)
[ -f "$ZSHCFG/aliases.zsh" ] && source "$ZSHCFG/aliases.zsh"

# Overrides de esta máquina, fuera del repo
[ -f "$ZSHCFG/local.zsh" ] && source "$ZSHCFG/local.zsh"
