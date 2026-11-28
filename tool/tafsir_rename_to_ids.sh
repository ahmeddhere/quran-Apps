#!/bin/sh
# Run ON THE SERVER, once. Renames each Tafsiir Sheikh's audio folder under
# Apache's /Tafsiir/ to his id, the folder the app now requests
# (TafsirAudioConfig, PerAyahTafsirReciters):
#
#   1  Sh_Abdiqani_Cayni           5  sh_mohamed_abdi_umal
#   2  sheikh_mohamed_dirir        6  sh_mohamed_moallim_hassan
#   3  sh_umar_faruq               7  sh_nuur_ali_jama
#   4  sh_hassan_gaab
#
# A plain rename: the files inside (and their space-free aliases from
# tafsir_server_aliases.sh) are untouched. Phones on an app build from before
# this change ask for the old names and get 404 until they update.
#
# The timing blobs in /var/lib/timing/Tafsiir/Sh_Abdiqani_Cayni are NOT moved:
# the timing manifest points at them there, and that is not Apache's root.
#
# Safe to run again: a folder already renamed is skipped.
#
# Usage:  sudo sh tafsir_rename_to_ids.sh [root]    (default /var/www/html/Tafsiir)
set -e
ROOT="${1:-/var/www/html/Tafsiir}"
cd "$ROOT"
while read -r id name; do
  if [ -e "$id" ]; then
    echo "$id: already there, $name left as it is"
  elif [ -d "$name" ]; then
    mv "$name" "$id"
    echo "$id: renamed from $name"
  else
    echo "$id: no folder $name to rename" >&2
  fi
done <<'EOF'
1 Sh_Abdiqani_Cayni
2 sheikh_mohamed_dirir
3 sh_umar_faruq
4 sh_hassan_gaab
5 sh_mohamed_abdi_umal
6 sh_mohamed_moallim_hassan
7 sh_nuur_ali_jama
EOF
