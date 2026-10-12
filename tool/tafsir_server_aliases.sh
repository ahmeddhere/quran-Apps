#!/bin/sh
# Run ON THE SERVER. Gives every tafsir file whose name has spaces a second,
# space-free name: "Tafsiirka Xisbiga 1-aad.mp3" is also reachable as
# "Tafsiirka_Xisbiga_1-aad.mp3".
#
# Why: some mobile networks route plain-HTTP traffic through a proxy that
# rewrites the %20 in a URL (as "+", or encoded twice), and the server then
# answers 404 for a file it has — the app's "This Tafsiir audio is not on the
# server yet". The app asks for the real name first and, on a 404, for the
# space-free one (TafsirAudioConfig.urlsFor).
#
# Hard links, not copies or symlinks: the same file under a second name, so no
# extra disk space and no Apache FollowSymLinks setting needed. The originals
# are untouched. Safe to run again; re-run it after uploading new files.
#
# Usage:  sudo sh tafsir_server_aliases.sh [folder]
set -e
DIR="${1:-/var/www/html/Tafsiir/Sh_Ali_Mohamed_Salah}"
cd "$DIR"
made=0
for f in *.mp3; do
  case "$f" in *" "*) ;; *) continue ;; esac
  alias=$(printf '%s' "$f" | tr ' ' '_')
  if [ ! -e "$alias" ]; then
    ln "$f" "$alias"
    made=$((made + 1))
  fi
done
echo "created $made space-free alias(es) in $DIR"
