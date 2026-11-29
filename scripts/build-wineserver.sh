#!/usr/bin/env bash
# build-wineserver.sh: builds the wineserver VIctory needs (native/wineserver/index-views-by-address.patch)
# from the same source as the installed Wine, and installs it where the launcher looks:
#   ~/.local/share/xcl-linux/wineserver-runtime/server/wineserver
#
# Without it every physical page the title maps costs ~1 ms of the wineserver: ~10x the frame time.
# The server must come from the same source as the Wine it serves (Fedora's has wine-staging, which
# changes the server protocol), so on Fedora this takes the installed Wine's source RPM. Elsewhere pass
# that source tree, already prepared as your distribution builds it: WINE_SRC=/path/to/wine-x.y
#
# Env: DEST (default ~/.local/share/xcl-linux/wineserver-runtime), WORK (default
# ~/.local/share/xcl-linux/wine-srpm), JOBS (default nproc).
set -euo pipefail
HERE=$(cd "$(dirname "$0")/.." && pwd)
PATCH="$HERE/native/wineserver/index-views-by-address.patch"
DEST="${DEST:-$HOME/.local/share/xcl-linux/wineserver-runtime}"
WORK="${WORK:-$HOME/.local/share/xcl-linux/wine-srpm}"
JOBS="${JOBS:-$(nproc)}"

if [[ -z ${WINE_SRC:-} ]]; then
    command -v rpm >/dev/null && command -v rpmbuild >/dev/null || {
        echo "Not an RPM system: set WINE_SRC to your Wine's prepared source tree." >&2; exit 1; }
    SRPM=$(rpm -q --qf '%{SOURCERPM}\n' wine-core | head -1)
    [[ $SRPM == *.src.rpm ]] || { echo "wine-core is not installed (rpm: $SRPM)." >&2; exit 1; }
    mkdir -p "$WORK"
    if [[ ! -f $WORK/$SRPM ]]; then
        echo "Downloading $SRPM"
        (cd "$WORK" && dnf download --source "${SRPM%.src.rpm}")
    fi
    TOP="$WORK/rpmbuild"
    rpm -i --define "_topdir $TOP" "$WORK/$SRPM"
    echo "Preparing the source as Fedora builds it (rpmbuild -bp)"
    rpmbuild -bp --nodeps --define "_topdir $TOP" "$TOP/SPECS/wine.spec" >"$WORK/prep.log" 2>&1 || {
        echo "rpmbuild -bp failed, see $WORK/prep.log" >&2; exit 1; }
    WINE_SRC=$(find "$TOP/BUILD" -maxdepth 3 -name configure -path '*wine-*' -printf '%h\n' | head -1)
fi
[[ -f $WINE_SRC/server/mapping.c ]] || { echo "No Wine source at $WINE_SRC" >&2; exit 1; }
cd "$WINE_SRC"

if patch -p1 -R --dry-run -s <"$PATCH" >/dev/null 2>&1; then
    echo "Patch already applied in $WINE_SRC"
else
    patch -p1 <"$PATCH"
fi
if [[ ! -f Makefile ]]; then
    echo "Configuring (server only)"
    ./configure --enable-win64 --without-x --without-freetype --disable-tests --without-mingw >configure.log 2>&1 || {
        echo "configure failed, see $WINE_SRC/configure.log" >&2; exit 1; }
fi
make -j"$JOBS" server/wineserver nls >make.log 2>&1 || make -j"$JOBS" server/wineserver >>make.log 2>&1 || {
    echo "build failed, see $WINE_SRC/make.log" >&2; exit 1; }

mkdir -p "$DEST/server" "$DEST/nls"
install -m 755 server/wineserver "$DEST/server/wineserver.new"
mv -f "$DEST/server/wineserver.new" "$DEST/server/wineserver"
cp -f nls/*.nls "$DEST/nls/" 2>/dev/null || true
echo "Installed $DEST/server/wineserver"
echo "The launcher starts it before the game (Settings: Custom WINESERVER). Check while the game runs:"
echo "  readlink /proc/\$(pgrep -x wineserver)/exe"
