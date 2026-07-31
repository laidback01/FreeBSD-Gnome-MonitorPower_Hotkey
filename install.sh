#!/bin/sh
#
# install.sh - copy the tools to a directory on your PATH.
#
# Usage:
#   sh install.sh                  install the tools in ~/.local/bin
#   sh install.sh /usr/local/bin   install them in a different directory
#
# The default installation writes only to your home directory. It changes no
# system service and no configuration file. Use doas if you give a directory
# that your user account cannot write to.

set -e

DEST=${1:-$HOME/.local/bin}
SRC=$(dirname "$0")/bin

[ -d "$SRC" ] || {
	echo "install.sh: cannot find bin/ in the same directory as this script" >&2
	exit 1
}

mkdir -p "$DEST"

for f in screens-off gnome-power-doctor; do
	install -m 0755 "$SRC/$f" "$DEST/$f"
	echo "installed $DEST/$f"
done

case ":$PATH:" in
*":$DEST:"*) ;;
*)
	echo
	echo "NOTE: $DEST is not on your PATH."
	echo "      Add the directory in your shell startup file, for example:"
	echo "        export PATH=\"\$HOME/.local/bin:\$PATH\""
	;;
esac

echo
echo "Now start the tool with this command: gnome-power-doctor"
