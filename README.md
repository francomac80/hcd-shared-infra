# hcd-shared-infra

Shared infrastructure and ops source-of-truth for both repositories:

- api-digital-medical-record
- app-digital-medical-record

## Structure

- docs/: runtime inventory, deployment checklists, runbooks.
- infra/nginx/: reverse proxy configs.
- infra/certbot/: certificate notes and renewal workflow.
- env/: production environment templates.

## Governance

- Any change to Nginx, DNS, SSL, or deployment topology must be updated here first.
- Both application repositories should reference this repository as source-of-truth.

## Bootstrap in each repo

1. Add a pointer document to this repository.
2. Keep a short local summary that links back to this repository.
3. Align copilot instructions to reference this repository for ops decisions.
