# layerdesk: login environment. Read by sh/bash logins and by the display manager's
# Xsession, so GUI-started programs (emacs --daemon from autostart, i3 exec) see the same tools.
# Interactive zsh additionally runs `mise activate` in ~/.zshrc.

case ":$PATH:" in
*":$HOME/.local/bin:"*) ;;
*) PATH="$HOME/.local/bin:$PATH" ;;
esac
# mise shims: resolve to the version pinned globally or by the project in the current dir.
case ":$PATH:" in
*":$HOME/.local/share/mise/shims:"*) ;;
*) PATH="$HOME/.local/share/mise/shims:$PATH" ;;
esac
export PATH

# shellcheck source=/dev/null
[ -r "$HOME/.profile.local" ] && . "$HOME/.profile.local"
