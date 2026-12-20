#!/bin/sh
#
# install.sh - copy the tools to a directory on your PATH.
#
# Usage:
#   sh install.sh                       install the tools in ~/.local/bin
#   sh install.sh /usr/local/bin        install them in a different directory
#   sh install.sh --autostart           also start screens-idle at graphical login
#
# The default installation writes only to your home directory. It changes no
# system service. --autostart writes one file in ~/.config/autostart.
# Use doas if you give a directory that your user account cannot write to.

set -e

AUTOSTART=0
if [ "$1" = "--autostart" ]; then
	AUTOSTART=1
	shift
fi

DEST=${1:-$HOME/.local/bin}
SRC=$(dirname "$0")/bin

[ -d "$SRC" ] || {
	echo "install.sh: cannot find bin/ in the same directory as this script" >&2
	exit 1
}

mkdir -p "$DEST"

for f in screens-off gnome-power-doctor screens-idle; do
	install -m 0755 "$SRC/$f" "$DEST/$f"
	echo "installed $DEST/$f"
done

if [ "$AUTOSTART" -eq 1 ]; then
	AUTO_DIR=$HOME/.config/autostart
	mkdir -p "$AUTO_DIR"
	cat > "$AUTO_DIR/screens-idle.desktop" <<EOF
[Desktop Entry]
Type=Application
Version=1.0
Name=Monitor low-power timer
Comment=Set the monitors to a low-power state after 30 minutes with no input
Exec=$DEST/screens-idle
Terminal=false
X-GNOME-Autostart-enabled=true
EOF
	echo "installed $AUTO_DIR/screens-idle.desktop"
fi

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
echo "Now read the suspend sequence with this command: gnome-power-doctor"
echo "The idle timer is this command: screens-idle"
if [ "$AUTOSTART" -eq 1 ]; then
	echo "screens-idle starts at the next graphical login."
fi
