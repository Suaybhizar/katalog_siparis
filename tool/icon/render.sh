#!/bin/bash
# Ikon PNG'lerini icon.html'den uretir (Git Bash + Chrome). Kokten calistir: bash tool/icon/render.sh
set -e
chrome="${CHROME:-/c/Program Files/Google/Chrome/Application/chrome.exe}"
page="file:///$(cygpath -m "$PWD")/tool/icon/icon.html"
res=android/app/src/main/res
profile=$(mktemp -d)

render() { # boyut, kip, dosya
  # Chrome'un en kucuk penceresi sinirli: buyuk cizilip olceklenir.
  "$chrome" --headless=new --disable-gpu --user-data-dir="$(cygpath -w "$profile")" --hide-scrollbars \
    --default-background-color=00000000 --allow-file-access-from-files --virtual-time-budget=2000 \
    --force-device-scale-factor="$(awk "BEGIN{print $1/512}")" --window-size=512,512 \
    --screenshot="$(cygpath -w "$PWD/$3")" "$page#$2" 2>/dev/null
}

i=0
densities=(mdpi hdpi xhdpi xxhdpi xxxhdpi)
for scale in 1 1.5 2 3 4; do
  d=${densities[$i]}; i=$((i + 1))
  render "$(awk "BEGIN{print 48*$scale}")" round "$res/mipmap-$d/ic_launcher.png"
  render "$(awk "BEGIN{print 108*$scale}")" fg "$res/mipmap-$d/ic_launcher_foreground.png"
done
render 32 round web/favicon.png
for size in 192 512; do
  render $size round "web/icons/Icon-$size.png"
  render $size full "web/icons/Icon-maskable-$size.png"
done
rm -rf "$profile"
