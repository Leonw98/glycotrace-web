#!/usr/bin/env bash
# Deploy glycotrace.co.uk to Cloudflare Pages from a CLEAN copy of the repo.
#
# Why: `wrangler pages deploy .` uploads the whole working folder and does NOT
# honour .assetsignore, so .env (Supabase service role key + access token),
# handover docs and scripts were publicly served until 2026-10-24.
#
# This builds the site from committed files only (git archive HEAD, so
# gitignored secrets can never be included), strips internal files, refuses
# to continue if anything secret-looking survives, then deploys.
#
# Usage: CLOUDFLARE_API_TOKEN=... ./deploy/deploy.sh
set -euo pipefail

cd "$(dirname "$0")/.."
[ -n "${CLOUDFLARE_API_TOKEN:-}" ] || { echo "CLOUDFLARE_API_TOKEN not set" >&2; exit 1; }
[ -z "$(git status --porcelain)" ] || { echo "Uncommitted changes: commit first, only HEAD is deployed" >&2; exit 1; }

out="$(mktemp -d)"
trap 'rm -rf "$out"' EXIT
git archive HEAD | tar -x -C "$out"

cd "$out"
rm -rf .git* .github deploy content-ideas docs Reports supabase .gstack .wrangler \
       node_modules glucose_tracker_v2.0 CNAME .assetsignore project_skills_manifest.txt
find . \( -name "*.md" -o -name "*.sh" -o -name "*.py" -o -name "*.bat" -o -name "*.ps1" \
          -o -name "*.bundle" -o -name "*.zip" -o -name "*.docx" -o -name "*.original.*" \
          -o -name ".env*" -o -name "*.env" -o -name "client_secret_*" -o -name "*token*.json" \) -delete

if grep -rIl -E "service_role|SUPABASE_ACCESS_TOKEN|sbp_[A-Za-z0-9]{20}|sb_secret_" . ; then
  echo "Refusing to deploy: the files above look like they contain secrets" >&2
  exit 1
fi

echo "Deploying $(find . -type f | wc -l) files from $(git -C "$OLDPWD" rev-parse --short HEAD)"
npx --yes wrangler pages deploy . --project-name glycotrace-web --branch master --commit-dirty=true
