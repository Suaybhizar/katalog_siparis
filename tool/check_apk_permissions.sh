#!/usr/bin/env bash
# APK'daki izinler tam olarak asagidakiler mi? Fazla veya eksik varsa cikis kodu 1.
#
#   bash tool/check_apk_permissions.sh <apk>
set -euo pipefail

expected=$(sort <<'LIST'
android.permission.ACCESS_NETWORK_STATE
android.permission.CAMERA
android.permission.INTERNET
android.permission.REQUEST_INSTALL_PACKAGES
com.suaybhizar.katalogsiparis.DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION
LIST
)

aapt=$(ls "$ANDROID_HOME"/build-tools/*/aapt2* | sort -V | tail -1)
actual=$("$aapt" dump permissions "$1" | sed -nE "s/^uses-permission[^:]*: name='([^']+)'.*/\1/p" | sort -u)

if ! diff <(echo "$expected") <(echo "$actual"); then
  echo "APK izinleri listeden farkli (< beklenen, > paketteki)." >&2
  exit 1
fi
echo "Izinler listeyle ayni."
