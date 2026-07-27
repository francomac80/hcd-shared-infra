#!/usr/bin/env bash
#
# Restricts inbound TCP/443 on this host to Cloudflare's published IP ranges.
# Run this ON THE VPS (as root / with sudo), over SSH, with a second SSH
# session open in parallel in case something goes wrong.
#
# What it does:
#   1. Downloads Cloudflare's current IPv4 + IPv6 ranges.
#   2. Adds `ufw allow from <cidr> to any port 443 proto tcp` for each range.
#   3. Removes any pre-existing generic "443 ALLOW Anywhere" rule so the
#      Cloudflare-only rules actually take effect.
#   4. Reloads ufw.
#
# Safe to re-run periodically (idempotent) — Cloudflare's ranges change
# occasionally. Consider a monthly cron entry.
#
# It intentionally does NOT touch port 80 or port 22: port 80 may still be
# needed for direct Let's Encrypt HTTP-01 validation, and SSH must never be
# gated behind this script.

set -euo pipefail

if [ "$(id -u)" -ne 0 ]; then
  echo "Run as root (sudo $0)" >&2
  exit 1
fi

TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

echo "==> Fetching Cloudflare IP ranges..."
curl -fsSL https://www.cloudflare.com/ips-v4 -o "$TMP_DIR/ips-v4.txt"
curl -fsSL https://www.cloudflare.com/ips-v6 -o "$TMP_DIR/ips-v6.txt"

if [ ! -s "$TMP_DIR/ips-v4.txt" ] || [ ! -s "$TMP_DIR/ips-v6.txt" ]; then
  echo "Failed to download Cloudflare ranges, aborting (no changes made)." >&2
  exit 1
fi

echo "==> Backing up current ufw rules to /root/ufw-backup-$(date +%F).txt"
ufw status numbered > "/root/ufw-backup-$(date +%F).txt" || true

echo "==> Adding allow rules for Cloudflare ranges on port 443/tcp..."
while IFS= read -r cidr; do
  [ -z "$cidr" ] && continue
  ufw allow from "$cidr" to any port 443 proto tcp comment 'cloudflare-443'
done < "$TMP_DIR/ips-v4.txt"

while IFS= read -r cidr; do
  [ -z "$cidr" ] && continue
  ufw allow from "$cidr" to any port 443 proto tcp comment 'cloudflare-443'
done < "$TMP_DIR/ips-v6.txt"

echo "==> Removing any pre-existing generic '443 ALLOW Anywhere' rule..."
# Repeatedly delete the first matching generic rule until none remain.
while ufw status numbered | grep -E "^\[[0-9]+\]\s+443(/tcp)?\s+ALLOW\s+Anywhere" >/dev/null 2>&1; do
  RULE_NUM=$(ufw status numbered | grep -E "^\[[0-9]+\]\s+443(/tcp)?\s+ALLOW\s+Anywhere" | head -n1 | sed -E 's/^\[([0-9]+)\].*/\1/')
  [ -z "$RULE_NUM" ] && break
  yes | ufw delete "$RULE_NUM"
done

echo "==> Reloading ufw..."
ufw reload

echo "==> Done. Current rules for port 443:"
ufw status numbered | grep 443 || true

echo
echo "IMPORTANT: keep your current SSH session open and verify from an"
echo "external network that https://api.historiaclinicadigital.ar and"
echo "https://app.historiaclinicadigital.ar still respond correctly"
echo "(through Cloudflare) before closing any session. If access breaks,"
echo "restore with: ufw disable  (from your still-open SSH session)"
