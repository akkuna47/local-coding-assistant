#!/usr/bin/env bash
# One-shot setup for the coding assistant on an Oracle Cloud Always Free Ampere A1 VM
# (Ubuntu 22.04 / 24.04, aarch64). Run on the VM as:   bash setup.sh
#
# Result: https://<your-host>  ->  password-protected web chat -> local Ollama models.
# Ollama and the app listen on 127.0.0.1 only; only Caddy (ports 80/443) is public.
#
# Optional environment variables:
#   DOMAIN=code.example.com   use your own domain (its DNS A record must point to this VM)
#   INSTALL_14B=0             skip the 14B model (saves ~9 GB disk, faster, weaker)
set -euo pipefail

if [ "$(id -u)" -ne 0 ]; then exec sudo -E bash "$0" "$@"; fi
HERE="$(cd "$(dirname "$0")" && pwd)"
[ -f "$HERE/app/server.py" ] && [ -f "$HERE/app/index.html" ] || { echo "Run this from the uploaded oci-deploy folder (app/ must be next to setup.sh)."; exit 1; }
[ "$(uname -m)" = "aarch64" ] || echo "Note: not an ARM VM ($(uname -m)). Continuing anyway."

echo "== 1/7 Packages"
export DEBIAN_FRONTEND=noninteractive
apt-get update -y
apt-get install -y curl ca-certificates zstd python3 debian-keyring debian-archive-keyring apt-transport-https gpg iptables-persistent

echo "== 2/7 Ollama"
command -v ollama >/dev/null || curl -fsSL https://ollama.com/install.sh | sh
mkdir -p /etc/systemd/system/ollama.service.d
cat > /etc/systemd/system/ollama.service.d/override.conf <<'EOF'
[Service]
Environment="OLLAMA_HOST=127.0.0.1:11434"
Environment="OLLAMA_KEEP_ALIVE=30m"
Environment="OLLAMA_MAX_LOADED_MODELS=1"
Environment="OLLAMA_NUM_PARALLEL=1"
EOF
systemctl daemon-reload
systemctl enable --now ollama
for i in $(seq 1 30); do curl -fs http://127.0.0.1:11434/api/tags >/dev/null && break; sleep 2; done

echo "== 3/7 Models (this downloads several GB)"
ollama pull qwen2.5-coder:7b
if [ "${INSTALL_14B:-1}" = "1" ]; then ollama pull qwen2.5-coder:14b; fi

echo "== 4/7 App"
id coder >/dev/null 2>&1 || useradd --system --home /opt/coder --shell /usr/sbin/nologin coder
mkdir -p /opt/coder
cp "$HERE/app/server.py" "$HERE/app/index.html" /opt/coder/
chown -R coder:coder /opt/coder
cat > /etc/systemd/system/coder-web.service <<'EOF'
[Unit]
Description=Coding assistant web app
After=network.target ollama.service

[Service]
User=coder
ExecStart=/usr/bin/python3 /opt/coder/server.py
Restart=always
NoNewPrivileges=true
ProtectSystem=strict
ProtectHome=true
PrivateTmp=true
Environment=APP_HOST=127.0.0.1
Environment=APP_PORT=8000

[Install]
WantedBy=multi-user.target
EOF
systemctl daemon-reload
systemctl enable --now coder-web

echo "== 5/7 Caddy (HTTPS + login)"
if ! command -v caddy >/dev/null; then
  curl -1sLf 'https://dl.cloudsmith.io/public/caddy/stable/gpg.key' | gpg --dearmor -o /usr/share/keyrings/caddy-stable-archive-keyring.gpg
  curl -1sLf 'https://dl.cloudsmith.io/public/caddy/stable/debian.deb.txt' > /etc/apt/sources.list.d/caddy-stable.list
  apt-get update -y
  apt-get install -y caddy
fi

if [ -n "${DOMAIN:-}" ]; then
  SITE="$DOMAIN"
else
  IP="$(curl -fs https://api.ipify.org)"
  SITE="${IP//./-}.sslip.io"     # free wildcard DNS: 1-2-3-4.sslip.io -> 1.2.3.4
fi
echo "Site address will be: https://$SITE"

read -r -p "Choose a login username: " AUTH_USER
while :; do
  read -r -s -p "Choose a LONG password (16+ chars): " PW1; echo
  read -r -s -p "Repeat password: " PW2; echo
  [ "$PW1" = "$PW2" ] && [ "${#PW1}" -ge 12 ] && break
  echo "Passwords differ or are shorter than 12 characters. Try again."
done
HASH="$(caddy hash-password --plaintext "$PW1")"
unset PW1 PW2

cat > /etc/caddy/Caddyfile <<EOF
$SITE {
	basic_auth {
		$AUTH_USER $HASH
	}
	encode gzip
	reverse_proxy 127.0.0.1:8000 {
		flush_interval -1
	}
}
EOF
chmod 640 /etc/caddy/Caddyfile
systemctl enable caddy
systemctl restart caddy

echo "== 6/7 Local firewall (Oracle Ubuntu images block 80/443 by default)"
iptables -C INPUT -p tcp -m multiport --dports 80,443 -j ACCEPT 2>/dev/null || \
  iptables -I INPUT 1 -p tcp -m multiport --dports 80,443 -j ACCEPT
netfilter-persistent save

echo "== 7/7 Self-check"
sleep 3
curl -fs http://127.0.0.1:8000/healthz && echo
systemctl is-active ollama coder-web caddy

cat <<EOF

DONE. Open:  https://$SITE
Log in with the username/password you just chose.

REMINDER: the Oracle Cloud NETWORK rule must also allow inbound TCP 80 and 443
(see DEPLOY.md, step 3). Until it does, the URL will not load from outside.
EOF
