# Variables de entorno y PATH

# typeset -U: el PATH no acumula duplicados aunque se recargue el shell
typeset -U path PATH

path=(
    "$HOME/.local/bin/scripts"
    "$HOME/.local/bin"
    $path
)
[ -d "$HOME/.opencode/bin" ] && path=("$HOME/.opencode/bin" $path)
export PATH

export EDITOR=nvim
export VISUAL=nvim

# Opciones por defecto de fzf (en vez de un alias, así no rompe scripts)
export FZF_DEFAULT_OPTS="--height 40% --reverse"

# Quickshell: permite que los QML escriban archivos vía XHR
export QML_XHR_ALLOW_FILE_WRITE=1
