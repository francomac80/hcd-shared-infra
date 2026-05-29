# Link Both Repositories

Goal: keep api-digital-medical-record and app-digital-medical-record aligned with shared infrastructure standards.

## Option A: Keep shared repo as sibling (recommended)

Expected layout:

- ~/hcd/hcd-shared-infra
- ~/hcd/api-digital-medical-record
- ~/hcd/app-digital-medical-record

In each application repo, add a reference document and copy the same Copilot ops section.

## Backend repo steps

1. Create docs/ops-source-of-truth.md with references to hcd-shared-infra.
2. Append Shared Ops Source Of Truth section in .github/copilot-instructions.md.
3. Commit changes.

## Frontend repo steps

1. Create docs/ops-source-of-truth.md with references to hcd-shared-infra.
2. Append Shared Ops Source Of Truth section in .github/copilot-instructions.md.
3. Commit changes.

## Optional: Use submodule in each repo

- git submodule add <REMOTE_URL_OF_hcd-shared-infra> shared/infra
- git commit -m "Add shared infra submodule"

To sync latest shared updates:

- git submodule update --remote --merge
- git add shared/infra
- git commit -m "Update shared infra"

## Minimal policy

- Nginx, DNS, SSL, and runtime topology changes must be done in hcd-shared-infra first.
- Application repositories only keep summaries and links to shared definitions.
