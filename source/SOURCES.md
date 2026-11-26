# Library source for Folio

Folio (Mac App Store build) plays video with two bundled libraries in
`Folio.app/Contents/Frameworks`: `libmpv.2.dylib`, and FreeType as `libfreetype.6.dylib`. They are
built from the unmodified sources below by
[`build-libmpv-lgpl.sh`](build-libmpv-lgpl.sh) in this folder; no patches are applied.

mpv, FFmpeg, libplacebo and FriBidi are licensed under the GNU Lesser General Public License,
version 2.1 or later. You may rebuild the libraries, with or without your own changes, and use
them in place of the bundled ones.

FreeType is used under the FreeType License and kept as a separate library. AAC audio is decoded by
macOS (AudioToolbox); FFmpeg's own AAC and VVC decoders are not built.

## Sources

| Component | Version | License | Original download | SHA-256 |
| :--- | :--- | :--- | :--- | :--- |
| freetype | 2.15.0 | FreeType License | https://downloads.sourceforge.net/project/freetype/freetype2/2.15.0/freetype-2.15.0.tar.xz | `93cd47eb719c325107f2d3cf087d06299e944c3b48a40b55537302304dea1dd5` |
| fribidi | 1.0.18 | LGPL 2.1+ | https://github.com/fribidi/fribidi/releases/download/v1.0.18/fribidi-1.0.18.tar.xz | `1de5e8073d035388b71d0b2d452b1da1f8caeea8a7702997b401fe1b6250727f` |
| harfbuzz | 15.2.0 | MIT | https://github.com/harfbuzz/harfbuzz/releases/download/15.2.0/harfbuzz-15.2.0.tar.xz | `e2ec49090744383cdbe7df808c1cedaafba06a97be8dc4211fe546ba585f12cb` |
| libass | 0.17.5 | ISC | https://github.com/libass/libass/releases/download/0.17.5/libass-0.17.5.tar.xz | `2dca25c0e0c837ddf00b52011b3f82cac1e4ddd3ad018227806b0c2288864acc` |
| dav1d | 1.5.5 | BSD 2-Clause | https://code.videolan.org/videolan/dav1d/-/archive/1.5.5/dav1d-1.5.5.tar.bz2 | `afc5378daba30eafd11d7b4f0ec863270d7b175f38393a2e1e0ff76f3a45c8b9` |
| ffmpeg | 9.1 | LGPL 2.1+ (built with --disable-gpl --disable-nonfree) | https://ffmpeg.org/releases/ffmpeg-9.1.tar.xz | `1a4d394ae63d190a526cd052eb4415c156b5c5e2df37efab41a7de0b8fde2433` |
| libplacebo | 7.387.0 | LGPL 2.1+ | https://code.videolan.org/videolan/libplacebo/-/archive/v7.387.0/libplacebo-v7.387.0.tar.bz2 | `14ceeeb14d1c08fcdb1a782a06129da11f842c6fddbf3a43c1c4061406ad03d2` |
| Vulkan-Headers | 1.4.309 | Apache 2.0 / MIT (headers only, needed to compile libplacebo) | https://github.com/KhronosGroup/Vulkan-Headers/archive/refs/tags/v1.4.309.tar.gz | `437925ada160d86ed763d29dcb9318c1bb0d024d7deaf77bc7c170b8eb6b6f10` |
| fast_float | 8.0.2 | MIT | https://github.com/fastfloat/fast_float/archive/refs/tags/v8.0.2.tar.gz | `e14a33089712b681d74d94e2a11362643bd7d769ae8f7e7caefe955f57f7eacd` |
| mpv | 0.42.0 | LGPL 2.1+ (built with -Dgpl=false) | https://github.com/mpv-player/mpv/archive/refs/tags/v0.42.0.tar.gz | `bcfebbfa2b65a6d88dc97ea18117831072373e38b5785a2afb874ed4df5070dd` |

The same archives are mirrored, byte for byte, as assets of the
[`libmpv-source-1`](https://github.com/lessthanchan/folio/releases/tag/libmpv-source-1) release of
this repository, in case an original link stops working.

## Build

Needs a Mac with the Xcode command line tools, `python3` and `pkg-config`.

```sh
./build-libmpv-lgpl.sh            # prints the output folder; the libraries are in its lib/
```

The script downloads the archives above, checks their SHA-256, and builds for the Mac it runs on
(minimum macOS 13.0).

## Use your build in Folio

```sh
cp libmpv-build/prefix/lib/libmpv.2.dylib libmpv-build/prefix/lib/libfreetype.6.dylib \
  /Applications/Folio.app/Contents/Frameworks/
codesign --force --deep --sign - /Applications/Folio.app
```

The second command signs the changed app for your own Mac; macOS will not start an app whose
contents no longer match its signature. A copy signed this way runs outside the App Store sandbox:
it keeps its own library list, and a Folio Pro purchase may not carry over to it. Do not add
`--preserve-metadata=entitlements`; macOS refuses to start a self-signed app that carries the App
Store entitlements.
