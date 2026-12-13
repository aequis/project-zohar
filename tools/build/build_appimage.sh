#!/bin/sh
# Called by the zohar_appimage target after zohar_archive has staged its files.
set -eu
out=$1
name=$2
export VERSION=$3 ARCH=x86_64
cache=$4/appimage
stage=$out/stage/$name
mkdir -p "$cache"
work=$(mktemp -d "$out/.appimage.XXXXXX")
trap 'rm -rf "$work"' EXIT
trap 'exit 1' HUP INT TERM

# Only this target needs the packaging tools. Check cached files on every build too.
fetch() {
    dest=$cache/$1-$2-$3
    if [ ! -f "$dest" ]; then
        curl --fail --location --retry 3 --silent --show-error \
            "https://github.com/AppImage/$1/releases/download/$2/$3" -o "$work/download"
        echo "$4  $work/download" | sha256sum --check >&2
        mv "$work/download" "$dest"
    fi
    echo "$4  $dest" | sha256sum --check >&2
    printf '%s\n' "$dest"
}

tool=$(fetch appimagetool 1.9.1 appimagetool-x86_64.AppImage \
    ed4ce84f0d9caff66f50bcca6ff6f35aae54ce8135408b3fa33abfc3cb384eb0)
runtime=$(fetch type2-runtime 20251108 runtime-x86_64 \
    2fca8b443c92510f1483a883f60061ad09b46b978b2631c807cd873a47ec260d)

cd "$work"
# Extract the packaging tool so building also works on hosts without FUSE.
install -m 755 "$tool" ./appimagetool
./appimagetool --appimage-extract >/dev/null
mkdir -p AppDir/usr
cp -a "$stage" AppDir/usr/bin
cat > AppDir/AppRun <<'RUN'
#!/bin/sh
root=$(dirname "$(readlink -f "$0")")
exec "$root/usr/bin/zohar" "$@"
RUN
chmod +x AppDir/AppRun
cat > AppDir/zohar.desktop <<'DESKTOP'
[Desktop Entry]
Type=Application
Name=Project Zohar
Exec=zohar
Icon=zohar
Categories=Game;RolePlaying;
Terminal=false
DESKTOP
cat > AppDir/zohar.svg <<'ICON'
<svg xmlns="http://www.w3.org/2000/svg" width="256" height="256" viewBox="0 0 256 256">
  <rect width="256" height="256" rx="54" fill="#101c33"/>
  <path fill="#65dded" d="M56 52H212L99 174H56L139 84H56Z"/>
  <path fill="#ffce72" d="M44 204L73 172H201V204Z"/>
</svg>
ICON
ln -s zohar.svg AppDir/.DirIcon
image=$name.AppImage
./squashfs-root/AppRun --runtime-file "$runtime" AppDir "$image"
sha256sum "$image" > "$image.sha256"
mv "$image" "$image.sha256" "$out/"
echo "AppImage: $out/$image"
