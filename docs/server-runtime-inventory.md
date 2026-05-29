# Server Runtime Inventory

Last updated: 2026-05-29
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
