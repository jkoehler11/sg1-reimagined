#!/bin/bash
# Makes the setup that players download, with all it needs inside: package.sh VERSION OUT_DIR [linux|windows]
#   AllianceReimagined-VERSION-setup-x86_64.AppImage, AllianceReimagined-VERSION-setup-amd64.deb, AllianceReimagined-VERSION-setup.exe, AllianceReimagined-VERSION-windows-x64.zip
# The AppImage and the .zip have recomplauncher.json in them: with it RecompLauncher installs, builds and starts the game without the window (src-tauri/src/launcher.rs).
# Runs in the container of the Dockerfile:  installer/build.sh ./package.sh 0.2.0 out
# The code inside is that of the last commit (tools/package.py). The .exe is built on Linux too, and has the archive at its own end (src-tauri/src/payload.rs).
set -euo pipefail
version=$1
mkdir -p "$2" work
out=$(cd "$2" && pwd)
cd "$(dirname "$0")"
export SG1_CACHE="${SG1_CACHE:-$HOME/.cache/sg1-release}"
name="AllianceReimagined-$version-setup"
[ node_modules/.package-lock.json -nt package-lock.json ] || npm ci --no-fund --no-audit
load() { python3 ../tools/package.py --version "$version" --out work --only "$1" --load; }

# Puts recomplauncher.json at the top of the AppImage, where launchers look for it. Tauri only takes files below usr/, so the image is opened and packed again with the tool it used.
with_play_file() {
	(cd work && rm -rf squashfs-root && "$1" --appimage-extract >/dev/null && cp ../recomplauncher.json squashfs-root/ && chmod -R a+rX squashfs-root &&
		ARCH=x86_64 OUTPUT="$2" LDAI_OUTPUT="$2" "$HOME/.cache/tauri/linuxdeploy-plugin-appimage-x86_64/linuxdeploy-plugin-appimage.AppImage" --appimage-extract-and-run --appdir squashfs-root)
	test -s "$2"
}

if [ "${3:-linux}" = linux ]; then
	load linux
	rm -rf src-tauri/target/release/bundle
	# The AppImage must not bring its own GStreamer and glib, nor what they work with: WebKit takes the computer's, and the two have to fit (RomMArcade #506).
	export LINUXDEPLOY_EXCLUDED_LIBRARIES="libgstreamer-1.0.so*;libgst*-1.0.so*;libglib-2.0.so*;libgobject-2.0.so*;libgio-2.0.so*;libgmodule-2.0.so*;libpcre2-8.so*;libmount.so*;libblkid.so*;libselinux.so*;libsystemd.so*;libudev.so*;libgnutls.so*;libnettle.so*;libhogweed.so*;libp11-kit.so*;libtasn1.so*;libnghttp2.so*"
	PATH="$PWD/bin:$PATH" npx tauri build --bundles deb,appimage --config "{\"version\": \"$version\", \"bundle\": {\"resources\": {\"../work/payload-linux.tar.gz\": \"payload.tar.gz\"}}}"
	with_play_file "$(ls "$PWD"/src-tauri/target/release/bundle/appimage/*.AppImage)" "$out/$name-x86_64.AppImage"
	mv src-tauri/target/release/bundle/deb/*.deb "$out/$name-amd64.deb"
fi
if [ "${3:-windows}" = windows ]; then
	load windows
	npx tauri build --runner cargo-xwin --target x86_64-pc-windows-msvc --no-bundle --config "{\"version\": \"$version\"}"
	python3 - src-tauri/target/x86_64-pc-windows-msvc/release/alliance-reimagined-setup.exe work/payload-windows.tar.gz "$out/$name.exe" "$out/AllianceReimagined-$version-windows-x64.zip" <<-'END'
		import shutil, struct, sys, os, zipfile
		exe, load, to, portable = sys.argv[1:]
		with open(to + ".part", "wb") as f:
		    for x in exe, load:
		        with open(x, "rb") as g:
		            shutil.copyfileobj(g, f, 1 << 20)
		    f.write(struct.pack("<Q", os.path.getsize(load)) + b"SG1-SETUP-LOAD-1")
		os.replace(to + ".part", to)
		# The load is packed already, so the .zip only holds it.
		with zipfile.ZipFile(portable + ".part", "w", zipfile.ZIP_STORED) as z:
		    z.write(to, "AllianceReimagined.exe")
		    z.write("recomplauncher.json", "recomplauncher.json")
		os.replace(portable + ".part", portable)
	END
fi
rm -rf work
ls -l "$out"
