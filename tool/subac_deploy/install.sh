#!/bin/bash
# Run ON THE SERVER as root, from the unpacked subac_deploy folder:
#     sudo bash ~/subac_deploy/install.sh
#
# Installs group Subac next to what already runs there, touching nothing of
# it: LiveKit (voice) and the small rooms service (codes and tokens), each
# its own systemd service, and two Apache paths, /subac/ and /livekit/.
# Stops before changing anything if what it finds is not what it expects.
# Safe to run again: keys and settings already in place are kept.
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
LIVEKIT_VERSION=1.13.11
NODE_IP="${NODE_IP:-212.47.78.160}"
PUBLIC_HOST="${PUBLIC_HOST:-$NODE_IP}"
APP_DIR=/opt/subac-rooms
ENV_FILE=/etc/subac-rooms.env
LK_DIR=/etc/livekit
LK_CONF=$LK_DIR/livekit.yaml

say()  { printf '\n==> %s\n' "$*"; }
stop() { printf '\nSTOPPED: %s\n' "$*" >&2; exit 1; }

# Who listens on TCP [port] — a process name, or nothing.
listener() {
  ss -ltnpH "sport = :$1" 2>/dev/null | grep -o 'users:(("[^"]*' | head -1 | cut -d'"' -f2 || true
}

[ "$(id -u)" = 0 ] || stop "run this as root"

# --- 1. look before touching anything ----------------------------------------
say "Checking the server"
command -v systemctl >/dev/null || stop "no systemd"
command -v apache2ctl >/dev/null || stop "no apache2ctl: this script only knows Apache
(add the two paths in config/apache-subac.conf to your web server by hand)"
command -v python3 >/dev/null || stop "no python3"
python3 -c 'import venv, ensurepip' 2>/dev/null || stop "python3 cannot make a venv:
    apt install python3-venv"
command -v curl >/dev/null || stop "no curl"

apache_version=$(apache2ctl -v | sed -n 's|.*Apache/\([0-9.]*\).*|\1|p')
echo "    Apache $apache_version"
printf '%s\n%s\n' 2.4.47 "$apache_version" | sort -V -C \
  || stop "Apache $apache_version is older than 2.4.47 (needed for websockets)"

who_443=$(listener 443)
echo "    port 443 served by: ${who_443:-nothing}"
case "$who_443" in apache2|httpd) ;; *)
  stop "HTTPS (443) is not served by Apache here, so /subac/ and /livekit/
would not be reachable over https" ;;
esac

for port in 7880 7881 8091; do
  owner=$(listener "$port")
  case "$owner" in ""|livekit-server|uvicorn|python3) ;; *)
    stop "port $port is already used by $owner" ;;
  esac
done

case "$(uname -m)" in
  x86_64) ARCH=amd64 ;;
  aarch64) ARCH=arm64 ;;
  *) stop "unknown CPU $(uname -m)" ;;
esac

# --- 2. users ----------------------------------------------------------------
say "Service users"
for u in livekit subac; do
  id "$u" >/dev/null 2>&1 || useradd --system --no-create-home --shell /usr/sbin/nologin "$u"
  echo "    $u"
done

# --- 3. LiveKit ----------------------------------------------------------------
say "LiveKit $LIVEKIT_VERSION"
have=$(/usr/local/bin/livekit-server --version 2>/dev/null | grep -o '[0-9][0-9.]*' | head -1 || true)
if [ "$have" = "$LIVEKIT_VERSION" ]; then
  echo "    already installed"
else
  tmp=$(mktemp -d)
  trap 'rm -rf "$tmp"' EXIT
  base="https://github.com/livekit/livekit/releases/download/v$LIVEKIT_VERSION"
  tarball="livekit_${LIVEKIT_VERSION}_linux_${ARCH}.tar.gz"
  curl -fsSL -o "$tmp/$tarball" "$base/$tarball"
  curl -fsSL -o "$tmp/checksums.txt" "$base/checksums.txt"
  (cd "$tmp" && grep " $tarball\$" checksums.txt | sha256sum -c -) \
    || stop "the LiveKit download does not match its checksum"
  tar -xzf "$tmp/$tarball" -C "$tmp" livekit-server
  install -m 755 "$tmp/livekit-server" /usr/local/bin/livekit-server
  echo "    installed /usr/local/bin/livekit-server"
fi

install -d -m 750 -o root -g livekit "$LK_DIR"
if [ -f "$LK_CONF" ]; then
  echo "    keeping $LK_CONF (and its keys)"
else
  api_key="API$(head -c 9 /dev/urandom | od -An -tx1 | tr -d ' \n')"
  api_secret=$(head -c 36 /dev/urandom | base64 | tr -d '\n/+=')
  sed -e "s|@NODE_IP@|$NODE_IP|" -e "s|@API_KEY@|$api_key|" \
      -e "s|@API_SECRET@|$api_secret|" "$HERE/config/livekit.yaml.in" > "$LK_CONF"
  chown root:livekit "$LK_CONF"
  chmod 640 "$LK_CONF"
  echo "    wrote $LK_CONF with new keys"
fi
# The rooms service signs tokens with the same pair: the line after `keys:`.
keyline=$(awk '/^keys:/{getline; print; exit}' "$LK_CONF" | sed 's/^ *//')
api_key=${keyline%%:*}
api_secret=${keyline#*: }
[ -n "$api_key" ] && [ -n "$api_secret" ] && [ "$api_key" != "$keyline" ] \
  || stop "could not read the keys back from $LK_CONF"

install -m 644 "$HERE/config/livekit.service" /etc/systemd/system/livekit.service

# --- 4. the rooms service ----------------------------------------------------
say "Rooms service in $APP_DIR"
install -d -m 755 "$APP_DIR"
install -m 644 "$HERE/code/subac_rooms.py" "$APP_DIR/subac_rooms.py"
if [ ! -x "$APP_DIR/venv/bin/uvicorn" ]; then
  python3 -m venv "$APP_DIR/venv"
  "$APP_DIR/venv/bin/pip" install --quiet --upgrade pip
  "$APP_DIR/venv/bin/pip" install --quiet 'fastapi>=0.110' 'uvicorn>=0.29'
fi
echo "    $("$APP_DIR/venv/bin/python" -c 'import fastapi; print("fastapi", fastapi.__version__)')"

(
  umask 027
  cat > "$ENV_FILE" <<EOF
LIVEKIT_API_KEY=$api_key
LIVEKIT_API_SECRET=$api_secret
LIVEKIT_API_URL=http://127.0.0.1:7880
LIVEKIT_PUBLIC_URL=wss://$PUBLIC_HOST/livekit
SUBAC_TRUST_FORWARDED=1
EOF
)
chown root:subac "$ENV_FILE"
chmod 640 "$ENV_FILE"
install -m 644 "$HERE/config/subac-rooms.service" /etc/systemd/system/subac-rooms.service

# --- 5. start both -------------------------------------------------------------
say "Starting"
systemctl daemon-reload
for unit in livekit subac-rooms; do
  systemctl enable --quiet "$unit"
  systemctl restart "$unit"
done
sleep 3
for unit in livekit subac-rooms; do
  systemctl is-active --quiet "$unit" || {
    journalctl -u "$unit" -n 30 --no-pager
    stop "$unit did not start (log above). Apache was not touched yet."
  }
  echo "    $unit running"
done
curl -fsS http://127.0.0.1:8091/healthz >/dev/null || stop "rooms service not answering"
curl -fsS http://127.0.0.1:7880/ >/dev/null || stop "LiveKit not answering"

# --- 6. Apache -----------------------------------------------------------------
say "Apache paths /subac/ and /livekit/"
CONF=/etc/apache2/conf-available/subac.conf
had_conf=0
if [ -f "$CONF" ]; then had_conf=1; cp "$CONF" "$CONF.bak"; fi
a2enmod -q proxy proxy_http proxy_wstunnel
install -m 644 "$HERE/config/apache-subac.conf" "$CONF"
a2enconf -q subac
if ! apache2ctl configtest 2>/tmp/subac-configtest; then
  cat /tmp/subac-configtest
  if [ "$had_conf" = 1 ]; then mv "$CONF.bak" "$CONF"; else a2disconf -q subac; rm -f "$CONF"; fi
  stop "Apache rejected the new config, so it was taken back out. LiveKit and
the rooms service are running but not reachable from outside."
fi
rm -f "$CONF.bak"
systemctl reload apache2
echo "    enabled"

# --- 7. firewall -----------------------------------------------------------------
say "Firewall"
if command -v ufw >/dev/null && ufw status | grep -q 'Status: active'; then
  ufw allow 7881/tcp comment 'LiveKit TCP' >/dev/null
  ufw allow 50000:50200/udp comment 'LiveKit media' >/dev/null
  echo "    ufw: opened 7881/tcp and 50000-50200/udp"
else
  echo "    ufw is not active; nothing changed here"
fi
echo "    If the hosting provider has its own firewall (a security group),"
echo "    open 7881/tcp and 50000-50200/udp there too."

# --- 8. check it end to end, through Apache --------------------------------------
say "Checking through https"
ticket=$(curl -fsSk -X POST -H 'content-type: application/json' \
  -d '{"name":"install-check"}' "https://127.0.0.1/subac/rooms") \
  || stop "creating a session through https://127.0.0.1/subac/rooms failed"
code=$(printf '%s' "$ticket" | python3 -c 'import json,sys; print(json.load(sys.stdin)["code"])')
curl -fsSk -X POST -H 'content-type: application/json' \
  -d '{"name":"install-check"}' "https://127.0.0.1/subac/rooms/$code/join" >/dev/null \
  || stop "joining session $code failed"
curl -fsSk "https://127.0.0.1/livekit/" >/dev/null || stop "https://…/livekit/ does not reach LiveKit"
echo "    session $code made and joined (it closes by itself in 10 minutes)"

say "Done. The app reaches it at https://$PUBLIC_HOST/subac and wss://$PUBLIC_HOST/livekit"
