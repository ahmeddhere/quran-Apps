# Group Subac server

What the app's group Subac needs on `212.47.78.160`, installed next to the
quran-image service without touching it:

| Piece | Where | Reached at |
|---|---|---|
| LiveKit 1.13.11 (voice) | `livekit.service`, `/etc/livekit/livekit.yaml` | `wss://212.47.78.160/livekit/` (signalling via Apache); media direct on 7881/tcp, 50000–50200/udp |
| Rooms service (codes, tokens) | `subac-rooms.service`, `/opt/subac-rooms`, `/etc/subac-rooms.env` | `https://212.47.78.160/subac/` via Apache, itself on 127.0.0.1:8091 |
| Apache paths | `/etc/apache2/conf-available/subac.conf` | — |

The LiveKit key pair is generated on the server on first install and never
leaves it; the app only ever sees short-lived per-person tokens. Nothing in
this folder is secret.

## Install

From the PC (repo root):

```bash
scp -r tool/subac_deploy root@212.47.78.160:~/
```

On the server:

```bash
sudo bash ~/subac_deploy/install.sh
```

It checks first (Apache ≥ 2.4.47 on 443, ports 7880/7881/8091 free, python3
venv), stops before changing anything if something is off, and ends by making
and joining a session through `https://127.0.0.1/subac`. If the hosting
provider has its own firewall, open **7881/tcp** and **50000–50200/udp** there
as well — without them the call connects but no one hears anyone.

Run it again to update the rooms service; keys are kept.

## Test the service locally

```bash
cd tool/subac_deploy/code
python -m unittest test_subac_rooms
```

## Undo

```bash
systemctl disable --now subac-rooms livekit
a2disconf subac && systemctl reload apache2
rm -rf /opt/subac-rooms /etc/subac-rooms.env /etc/livekit \
  /etc/systemd/system/{livekit,subac-rooms}.service \
  /etc/apache2/conf-available/subac.conf /usr/local/bin/livekit-server
systemctl daemon-reload
```
