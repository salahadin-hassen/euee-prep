#!/usr/bin/env bash
# Checks a studio preview deployment before it is used for review
# (docs/release-review-branch.md). Read-only: GET requests, plus POSTs that
# the read-only gate must refuse before they reach any handler.
#
#   PREVIEW_URL=https://<preview>.vercel.app \
#   PROD_URL=https://euee-prep-ajd8.vercel.app \
#   VERCEL_BYPASS=<protection bypass token, optional> \
#   bash tools/release/verify-preview.sh
#
# VERCEL_BYPASS: Vercel → Project → Settings → Deployment Protection →
# "Protection Bypass for Automation". Read from the environment, never printed.
# Without it, only the "preview is protected" check runs against the preview.
#
# EXPECT_PROTECTED=0 skips that check (local runs). EXPECT_PAPERS (default 52)
# is the number of papers production should list. Signed URLs are never printed.
set -uo pipefail

PREVIEW_URL="${PREVIEW_URL:?set PREVIEW_URL}"
PROD_URL="${PROD_URL:-}"
EXPECT_PROTECTED="${EXPECT_PROTECTED:-1}"
EXPECT_PAPERS="${EXPECT_PAPERS:-52}"
fails=0
tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT

ok()   { echo "ok    $*"; }
bad()  { echo "FAIL  $*"; fails=$((fails + 1)); }
skip() { echo "skip  $*"; }

# req METHOD URL [extra curl args…] → writes body to $tmp/body, headers to $tmp/h, prints status
req() {
  local method="$1" url="$2"; shift 2
  local auth=()
  [ -n "${VERCEL_BYPASS:-}" ] && auth=(-H "x-vercel-protection-bypass: $VERCEL_BYPASS")
  curl -s -o "$tmp/body" -D "$tmp/h" -w '%{http_code}' -X "$method" "${auth[@]}" "$@" "$url"
}
header() { grep -i "^$1:" "$tmp/h" | head -1 | cut -d: -f2- | tr -d ' \r'; }
json() { python3 -c "import json,sys; d=json.load(open('$tmp/body')); print($1)" 2>/dev/null; }

echo "== preview"

if [ "$EXPECT_PROTECTED" = "1" ]; then
  code=$(VERCEL_BYPASS='' req GET "$PREVIEW_URL/")
  case "$code" in
    401|403) ok "preview refuses visitors without Vercel login ($code)" ;;
    30[1278]) loc=$(header location)
              if [[ "$loc" == *vercel.com* ]]; then ok "preview sends visitors to Vercel login ($code)"
              else bad "preview redirects to $loc instead of Vercel login"; fi ;;
    *) bad "preview is reachable without Vercel login (HTTP $code). Turn on Vercel Authentication." ;;
  esac
fi

if [ "$EXPECT_PROTECTED" = "1" ] && [ -z "${VERCEL_BYPASS:-}" ]; then
  skip "remaining preview checks need VERCEL_BYPASS"
else
  code=$(req GET "$PREVIEW_URL/api/deployment-mode")
  if [ "$code" = 200 ] && [ "$(json 'd["writable"]')" = "False" ]; then
    ok "preview reports read-only ($(json 'd["environment"]'))"
  else
    bad "preview deployment-mode: HTTP $code, writable=$(json 'd.get("writable")')"
  fi

  for path in /api/worker/claim-next /api/worker/complete; do
    code=$(req POST "$PREVIEW_URL$path" -H 'content-type: application/json' --data '{}')
    if [ "$code" = 403 ] && [ "$(header x-studio-read-only)" = 1 ]; then ok "POST $path refused by the read-only gate"
    else bad "POST $path: HTTP $code (expected 403 from the read-only gate)"; fi
  done

  code=$(req POST "$PREVIEW_URL/" -H 'Next-Action: 0000000000000000000000000000000000000000' -H 'content-type: text/plain' --data '[]')
  if [ "$code" = 403 ] && [ "$(header x-studio-read-only)" = 1 ]; then ok "server action POST refused by the read-only gate"
  else bad "server action POST: HTTP $code (expected 403)"; fi

  code=$(req GET "$PREVIEW_URL/api/papers/biology-2017-natural_science/1.0.0/download")
  if [ "$code" = 403 ]; then ok "preview refuses paper downloads (no log writes from previews)"
  else bad "preview paper download: HTTP $code (expected 403)"; fi

  code=$(req GET "$PREVIEW_URL/projects")
  loc=$(header location)
  if [[ "$code" =~ ^30[1278]$ ]] && [[ "$loc" == *"/login"* ]]; then ok "studio pages redirect to login without a session"
  else bad "GET /projects without a session: HTTP $code location=$loc"; fi

  code=$(req GET "$PREVIEW_URL/api/published-papers")
  if [ "$code" = 200 ]; then
    preview_count=$(json 'len(d["papers"])')
    leaked=$(json '",".join(sorted({k for p in d["papers"] for k in p} - {"id","pack_id","subject_slug","subject_title","stream","year","title","question_count","pack_version","size_bytes","storage_path","published_at","minimum_app_version","updated_at","download_url"}))')
    if [ -z "$leaked" ]; then ok "preview catalog lists $preview_count papers, catalog fields only"
    else bad "preview catalog exposes extra fields: $leaked"; fi
  else
    bad "preview catalog: HTTP $code"
  fi

  csp=$(header content-security-policy-report-only)
  [ -n "$csp" ] && ok "CSP (report-only) header present" || bad "no CSP report-only header"
fi

echo "== production"
if [ -z "$PROD_URL" ]; then
  skip "PROD_URL not set"
else
  code=$(VERCEL_BYPASS='' req GET "$PROD_URL/api/published-papers")
  if [ "$code" = 200 ]; then
    n=$(json 'len(d["papers"])')
    [ "$n" = "$EXPECT_PAPERS" ] && ok "production catalog lists $n papers" || bad "production catalog lists $n papers (expected $EXPECT_PAPERS)"
    url=$(json 'd["papers"][0]["download_url"]')
    if [ -n "$url" ]; then
      magic=$(curl -s -L -r 0-3 "$url" | od -An -c | tr -d ' ')
      [ "$magic" = "PK003004" ] && ok "a production paper downloads (ZIP header seen)" || bad "production download did not return a ZIP"
    fi
  else
    bad "production catalog: HTTP $code"
  fi

  code=$(VERCEL_BYPASS='' req GET "$PROD_URL/api/deployment-mode")
  if [ "$code" = 200 ]; then
    [ "$(json 'd["writable"]')" = "True" ] && ok "production reports writable" || bad "production reports read-only: $(json 'd.get("reason")')"
  elif [ "$code" = 404 ]; then
    skip "production runs a build without /api/deployment-mode (older code)"
  else
    bad "production deployment-mode: HTTP $code"
  fi
fi

echo
if [ "$fails" -eq 0 ]; then echo "all checks passed"; else echo "$fails check(s) failed"; exit 1; fi
