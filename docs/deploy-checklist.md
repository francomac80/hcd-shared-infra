# Deploy Checklist

## Pre-check

- Cloudflare records exist for root, www, app, api.
- For certificate issuance, set records to DNS only.
- Confirm host nginx is active.
- Confirm backend container is up on 127.0.0.1:3000.
- Confirm frontend container is up on 127.0.0.1:8081.

## Apply

1. Validate nginx config: nginx -t
2. Reload nginx: systemctl reload nginx
3. Validate endpoints:
   - https://historiaclinicadigital.ar
   - https://app.historiaclinicadigital.ar
   - https://api.historiaclinicadigital.ar

## SSL

1. Issue/renew certificate with certbot.
2. Re-test HTTPS on all domains.
3. Set Cloudflare back to proxied after origin HTTPS is healthy.
4. Keep SSL mode in Cloudflare as Full (strict).
