#!/bin/sh
# Builds an LGPL 2.1+ libmpv.2.dylib (ffmpeg, libass, libplacebo, dav1d linked in statically) for
# the Mac App Store build, plus libfreetype.6.dylib beside it. No GPL or nonfree parts; they depend
# only on each other and on system libraries.
# FreeType stays a separate library: its license (FTL) has a credit clause the LGPL 2.1 does not
# allow to be added to an LGPL work, so its code must not be inside libmpv.
# Needs Xcode command line tools, python3 and pkg-config. Builds for the Mac it runs on.
# Usage: build-libmpv-lgpl.sh [work-dir]   -> prints the prefix holding lib/libmpv.2.dylib
set -eu

WORK=${1:-$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)/libmpv-build}
SRC="$WORK/src"; OUT="$WORK/prefix"; BLD="$WORK/build"
JOBS=$(sysctl -n hw.ncpu)
# Must match LSMinimumSystemVersion in Info.plist.
export MACOSX_DEPLOYMENT_TARGET=13.0
# Only our own prefix: nothing from Homebrew may leak into the link.
export PKG_CONFIG_LIBDIR="$OUT/lib/pkgconfig"
export PKG_CONFIG_PATH=

mkdir -p "$SRC" "$BLD" "$OUT/licenses"
[ -x "$WORK/venv/bin/pip" ] || python3 -m venv "$WORK/venv"
# jinja2: libplacebo's shader generator needs it (its tarball ships without the bundled copy).
"$WORK/venv/bin/pip" -q --disable-pip-version-check install meson ninja jinja2
PATH="$WORK/venv/bin:$PATH"

fetch() { # name url sha256
  f="$SRC/$(basename "$2")"
  [ -f "$f" ] || curl -fsSL -o "$f" "$2"
  echo "$3  $f" | shasum -a 256 -c - >/dev/null
  [ -n "$(ls -A "$SRC/$1" 2>/dev/null)" ] || { mkdir -p "$SRC/$1" && tar xf "$f" -C "$SRC/$1" --strip-components 1; }
}
fetch freetype https://downloads.sourceforge.net/project/freetype/freetype2/2.15.0/freetype-2.15.0.tar.xz 93cd47eb719c325107f2d3cf087d06299e944c3b48a40b55537302304dea1dd5
fetch fribidi https://github.com/fribidi/fribidi/releases/download/v1.0.18/fribidi-1.0.18.tar.xz 1de5e8073d035388b71d0b2d452b1da1f8caeea8a7702997b401fe1b6250727f
fetch harfbuzz https://github.com/harfbuzz/harfbuzz/releases/download/15.2.0/harfbuzz-15.2.0.tar.xz e2ec49090744383cdbe7df808c1cedaafba06a97be8dc4211fe546ba585f12cb
fetch libass https://github.com/libass/libass/releases/download/0.17.5/libass-0.17.5.tar.xz 2dca25c0e0c837ddf00b52011b3f82cac1e4ddd3ad018227806b0c2288864acc
fetch dav1d https://code.videolan.org/videolan/dav1d/-/archive/1.5.5/dav1d-1.5.5.tar.bz2 afc5378daba30eafd11d7b4f0ec863270d7b175f38393a2e1e0ff76f3a45c8b9
fetch ffmpeg https://ffmpeg.org/releases/ffmpeg-9.1.tar.xz 1a4d394ae63d190a526cd052eb4415c156b5c5e2df37efab41a7de0b8fde2433
fetch libplacebo https://code.videolan.org/videolan/libplacebo/-/archive/v7.387.0/libplacebo-v7.387.0.tar.bz2 14ceeeb14d1c08fcdb1a782a06129da11f842c6fddbf3a43c1c4061406ad03d2
# libplacebo's tarball ships without its submodules; it needs these two (headers only), Vulkan even
# with the Vulkan renderer off. shortcut: checksums pinned from the first download, not from published ones.
fetch libplacebo/3rdparty/Vulkan-Headers https://github.com/KhronosGroup/Vulkan-Headers/archive/refs/tags/v1.4.309.tar.gz 437925ada160d86ed763d29dcb9318c1bb0d024d7deaf77bc7c170b8eb6b6f10
fetch libplacebo/3rdparty/fast_float https://github.com/fastfloat/fast_float/archive/refs/tags/v8.0.2.tar.gz e14a33089712b681d74d94e2a11362643bd7d769ae8f7e7caefe955f57f7eacd
fetch mpv https://github.com/mpv-player/mpv/archive/refs/tags/v0.42.0.tar.gz bcfebbfa2b65a6d88dc97ea18117831072373e38b5785a2afb874ed4df5070dd

mes() { # name, then meson options. .done holds the options, so changing them rebuilds.
  n=$1; shift
  [ "$(cat "$BLD/$n/.done" 2>/dev/null)" = "$*" ] && return 0
  rm -rf "$BLD/$n"
  meson setup "$BLD/$n" "$SRC/$n" --prefix "$OUT" --libdir lib --buildtype release \
    -Ddefault_library=static -Dauto_features=disabled "$@"
  meson install -C "$BLD/$n"
  echo "$*" > "$BLD/$n/.done"
}

mes freetype -Dzlib=system -Ddefault_library=shared
rm -f "$OUT/lib/libfreetype.a" # a static copy would end up inside libmpv
install_name_tool -id @rpath/libfreetype.6.dylib "$OUT/lib/libfreetype.6.dylib"
mes fribidi -Ddocs=false -Dbin=false -Dtests=false
mes harfbuzz -Dfreetype=enabled -Dtests=disabled -Dutilities=disabled \
  -Dgpu=disabled -Dsubset=disabled -Draster=disabled -Dvector=disabled
mes libass -Dcoretext=enabled -Dasm=enabled
mes dav1d -Denable_tools=false -Denable_tests=false -Denable_examples=false
mes libplacebo -Ddemos=false

# VVC is left out: a patent-encumbered decoder for a format hardly any file uses.
# AAC is decoded by macOS (the aac_at decoder, AudioToolbox) instead of FFmpeg's own decoders.
FF="--disable-gpl --disable-nonfree --enable-static --disable-shared --enable-pic
  --disable-programs --disable-doc --disable-avdevice --disable-encoders --disable-muxers
  --disable-network --disable-autodetect --disable-debug --disable-decoder=vvc,aac,aac_fixed,aac_latm
  --enable-zlib --enable-bzlib --enable-iconv --enable-videotoolbox --enable-audiotoolbox
  --enable-libdav1d"
if [ "$(cat "$BLD/ffmpeg/.done" 2>/dev/null)" != "$FF" ]; then
  rm -rf "$BLD/ffmpeg"; mkdir -p "$BLD/ffmpeg"
  # shellcheck disable=SC2086 # FF is a list of options
  (cd "$BLD/ffmpeg" && "$SRC/ffmpeg/configure" --prefix="$OUT" --cc=clang $FF >/dev/null
   make -j"$JOBS" >/dev/null && make install >/dev/null)
  echo "$FF" > "$BLD/ffmpeg/.done"
fi

# Always rebuild mpv: cheap, and it is the artifact. Our deps are static, so pkg-config must also
# report their private libs (frameworks, zlib…); meson's prefer_static would break system iconv.
printf '#!/bin/sh\nexec pkg-config --static "$@"\n' > "$WORK/pkg-config-static"
chmod +x "$WORK/pkg-config-static"
export PKG_CONFIG="$WORK/pkg-config-static"
n=mpv
rm -rf "$BLD/$n"
meson setup "$BLD/$n" "$SRC/$n" --prefix "$OUT" --libdir lib --buildtype release \
  --default-library shared -Dauto_features=disabled \
  -Dgpl=false -Dcplayer=false -Dlibmpv=true -Dbuild-date=false -Dgl=disabled \
  -Diconv=enabled -Dzlib=enabled -Dcoreaudio=enabled
meson install -C "$BLD/$n"
install_name_tool -id @rpath/libmpv.2.dylib "$OUT/lib/libmpv.2.dylib"

rm -rf "$OUT/licenses"
for n in mpv ffmpeg libass libplacebo dav1d freetype fribidi harfbuzz libplacebo/3rdparty/fast_float; do
  d="$OUT/licenses/$(basename "$n")"; mkdir -p "$d"
  for f in LICENSE.LGPL Copyright COPYING.LGPLv2.1 LICENSE.md COPYING LICENSE LICENSE.TXT docs/FTL.TXT LICENSE-MIT; do
    [ -f "$SRC/$n/$f" ] && cp "$SRC/$n/$f" "$d/"
  done
done

# Self-check: LGPL configuration, and no dependency outside the system.
grep -q 'CONFIG_GPL 0' "$BLD/ffmpeg/config.h"
grep -q 'CONFIG_NONFREE 0' "$BLD/ffmpeg/config.h"
for d in VVC AAC AAC_FIXED AAC_LATM; do
  grep -q "CONFIG_${d}_DECODER 0" "$BLD/ffmpeg/config_components.h"
done
grep -q 'CONFIG_AAC_AT_DECODER 1' "$BLD/ffmpeg/config_components.h"
if nm -gU "$OUT/lib/libmpv.2.dylib" | grep -q ' _FT_Init_FreeType$'; then
  echo "FreeType code is inside libmpv" >&2; exit 1
fi
if otool -L "$OUT/lib/libmpv.2.dylib" "$OUT/lib/libfreetype.6.dylib" | grep -v ':$' |
  grep -Ev '^\s*(/usr/lib/|/System/Library/|@rpath/libmpv|@rpath/libfreetype)'; then
  echo "links outside the system (above)" >&2; exit 1
fi
echo "$OUT"
