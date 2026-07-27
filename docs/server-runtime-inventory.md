# Server Runtime Inventory

Last updated: 2026-07-27
Owner: ops

## 1) High-level topology

- Domain provider: Cloudflare DNS
- VPS provider: Hostinger
- Backend runtime: Docker container
- Object storage runtime: MinIO Docker container
- Reverse proxy runtime: system nginx (not Docker)
- Database runtime: MySQL on host (not Docker)

## 2) Current runtime status (confirmed)

### Docker containers

- api-hcd-api
  - Image: api-digital-medical-record-api
  - Port mapping: 127.0.0.1:3000 -> 3000/tcp
  - Purpose: backend API

- api-hcd-minio
  - Image: quay.io/minio/minio:latest
  - Port mapping: 127.0.0.1:9000-9001 -> 9000-9001/tcp
  - Purpose: object storage

### System services

- nginx.service is active and running via systemd
- Nginx is the public entrypoint for HTTP/HTTPS
- MySQL runs directly on the VPS host (system service)
- Main site config file: /etc/nginx/sites-available/default (enabled via /etc/nginx/sites-enabled/default)

## 3) DNS model (target)

- historiaclinicadigital.ar: static landing
- www.historiaclinicadigital.ar: alias to root
- app.historiaclinicadigital.ar: web app (login/auth)
- api.historiaclinicadigital.ar: backend API

## 4) Reverse proxy model (target)

- app host proxies to 127.0.0.1:8081 (frontend container)
- api host proxies to 127.0.0.1:3000 (backend container)
- root host serves static landing files

## 5) Certificates

Preferred issuance path:

- certbot with nginx plugin on host nginx

Domains in same cert:

- historiaclinicadigital.ar
- www.historiaclinicadigital.ar
- app.historiaclinicadigital.ar
- api.historiaclinicadigital.ar

## 6) Firewall (ufw) — confirmed 2026-07-27

- ufw is **active**, enabled on boot.
- Default policy: `deny (incoming)`, `allow (outgoing)`, `deny (routed)`.
- Allowed inbound rules:
  - `22/tcp` (SSH) — Anywhere (IPv4 + IPv6).
  - `80/tcp` (HTTP) — Anywhere (kept open for direct Let's Encrypt HTTP-01 validation and the static landing site).
  - `443/tcp` (HTTPS) — **only from Cloudflare's published IP ranges** (IPv4 + IPv6), tagged with comment `cloudflare-443`. No generic "Anywhere" rule exists for 443.
  - `3306/tcp` (MySQL) — **only from the Docker Compose network subnet** used by the API container (see §7), tagged with comment `mysql-from-api-containers`. MySQL is NOT reachable from the public internet.
- Rationale: the app previously trusted the entire `X-Forwarded-For` chain (`trust proxy: true`) in the Express app, which let a client bypass rate limiting / spoof audit-log IPs by sending a fake header directly to the origin. Restricting 443 to Cloudflare's ranges makes that header trustworthy in combination with `app.set('trust proxy', 2)` in `api-hcd`.
- Maintenance: Cloudflare's IP ranges can change. Re-run the bootstrap script periodically (see below) — it's idempotent.
- Bootstrap/refresh script: [infra/firewall/cloudflare-only-443.sh](../infra/firewall/cloudflare-only-443.sh) — downloads Cloudflare's current ranges from `https://www.cloudflare.com/ips-v4` / `ips-v6` and re-adds the `allow ... port 443` rules. Does not touch port 22/80, and does not enable ufw by itself.
- Recovery if locked out: Hostinger's browser-based VPS console works independently of network/SSH, so it's the fallback if a firewall change ever blocks SSH. `sudo ufw disable` from that console reverts to fully open.

## 7) MySQL <-> Docker network connectivity — confirmed 2026-07-27

- MySQL runs as a systemd service directly on the VPS host (not containerized).
- `bind-address` in `/etc/mysql/mysql.conf.d/mysqld.cnf` must be `0.0.0.0` (was previously `127.0.0.1` in at least one backup file `mysqld.cnf.bak`, which would make MySQL unreachable from any container). Confirmed listening on `0.0.0.0:3306` after fix.
- The API container reaches MySQL via `host.docker.internal` (mapped through `extra_hosts: host-gateway` in `docker-compose.prod.yml`), which resolves to the Docker host-gateway IP (observed as `172.16.0.1`, distinct from the compose project's own bridge subnet).
- Docker Compose project network for `api-hcd`: `api-digital-medical-record_hcd-net`, subnet `172.16.2.0/24`, gateway `172.16.2.1`. This is the subnet allow-listed in the ufw MySQL rule (§6). If the compose project name or network ever changes, the ufw rule must be updated to the new subnet:
  ```bash
  NET_NAME=$(docker inspect api-hcd-api --format '{{range $k,$v := .NetworkSettings.Networks}}{{$k}}{{end}}')
  NET_SUBNET=$(docker network inspect "$NET_NAME" --format '{{(index .IPAM.Config 0).Subnet}}')
  sudo ufw allow from "$NET_SUBNET" to any port 3306 proto tcp comment 'mysql-from-api-containers'
  ```

### Troubleshooting runbook: "Base de datos no disponible" / Prisma `P1001`

Symptom: frontend login shows "Base de datos no disponible. Intente nuevamente." and `api-hcd-api` is stuck in a `Restarting` loop with `Error: P1001: Can't reach database server at host.docker.internal:3306` in `docker compose logs api`.

Check in this order:

1. `docker compose -f docker-compose.prod.yml ps -a` — confirm the container is actually restarting (not just slow to start).
2. `sudo systemctl is-active mysql` and `sudo ss -ltnp | grep 3306` — MySQL must be active and listening on `0.0.0.0:3306`, not only `127.0.0.1:3306`.
3. `sudo ufw status numbered | grep 3306` — must show an `ALLOW IN` rule from the Docker network subnet (§7), not just from `Anywhere` (which would defeat the purpose) or missing entirely.
4. Test connectivity from inside the exact service network without starting the full app:
   ```bash
   docker compose -f docker-compose.prod.yml run --rm --no-deps api node -e \
     "const net=require('net');const s=net.connect(3306,'host.docker.internal');\
      s.on('connect',()=>{console.log('tcp-ok');process.exit(0)});\
      s.on('error',e=>{console.error('tcp-fail:',e.message);process.exit(1)});\
      setTimeout(()=>{console.error('tcp-timeout');process.exit(2)},4000);"
   ```
   `tcp-ok` confirms network-level reachability; if this fails, the issue is bind-address or ufw (steps 2-3). If this succeeds but Prisma still fails, the issue is credentials/grants (Prisma error code `P1000`, not `P1001`) or the `DATABASE_URL` value itself.
5. Once fixed, `docker compose -f docker-compose.prod.yml up -d api` and re-check `docker compose logs --tail=120 api` for a clean startup (no `P1001`), then `curl -i http://127.0.0.1:3000/hcd/api/user/me` (expect `401`/`403`, not a connection error).
