#!/bin/bash
# Privacy audit (PLAN section 9). Fails if the code could touch the network.
# Usage: Scripts/privacy-audit.sh [--root DIR] [--binary APP_PATH]
set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
BINARY=""
while [ $# -gt 0 ]; do
  case "$1" in
    --root) ROOT="$2"; shift 2 ;;
    --binary) BINARY="$2"; shift 2 ;;
    *) echo "unknown argument: $1" >&2; exit 2 ;;
  esac
done

ALLOWED_URL='https://github.com/blankfold/steady/releases/latest'
SYMBOLS='URLSession|URLRequest|import Network|NWConnection|NWPathMonitor|WKWebView|SFSafari|CFNetwork|CFStream|getaddrinfo|CFSocket|NSStream|NSURLConnection|import WebKit'
fail=0
report() { echo "FAIL: $1"; fail=1; }

# Source files: Swift sources and string catalogs of the shipping targets and tests.
files=$(find "$ROOT/SteadyCore" "$ROOT/Steady" "$ROOT/SteadyTests" \
  \( -name '*.swift' -o -name '*.xcstrings' \) -type f 2>/dev/null)

if [ -n "$files" ]; then
  # Network symbols.
  hits=$(echo "$files" | xargs grep -nE "$SYMBOLS" 2>/dev/null)
  [ -n "$hits" ] && report "network symbol in source:" && echo "$hits"
  # Raw sockets (socket( / connect( calls with BSD names).
  hits=$(echo "$files" | xargs grep -nE '\b(socket|connect|bind|listen)\(' 2>/dev/null | grep -vE '^\S+:[0-9]+:\s*//')
  [ -n "$hits" ] && report "possible socket call:" && echo "$hits"
  # http(s) literals other than the releases page.
  hits=$(echo "$files" | xargs grep -nE 'https?://' 2>/dev/null | grep -vF "$ALLOWED_URL")
  [ -n "$hits" ] && report "URL literal other than the releases page:" && echo "$hits"
fi

# Entitlements and project.yml: no network entitlement.
ents=$(find "$ROOT" -maxdepth 4 \( -name '*.entitlements' -o -name 'project.yml' \) -type f \
  -not -path '*/build/*' 2>/dev/null)
if [ -n "$ents" ]; then
  hits=$(echo "$ents" | xargs grep -nE 'com\.apple\.security\.(network|device)' 2>/dev/null)
  [ -n "$hits" ] && report "network entitlement:" && echo "$hits"
fi

# Optional: scan the built app binary.
if [ -n "$BINARY" ]; then
  exe=$(find "$BINARY/Contents/MacOS" -type f 2>/dev/null | head -1)
  if [ -z "$exe" ]; then
    report "no executable found in $BINARY"
  else
    # `import X` lines only exist in source; frameworks are checked with otool below.
    hits=$(strings -a "$exe" | grep -E "$SYMBOLS" | head -20)
    [ -n "$hits" ] && report "network symbol in binary:" && echo "$hits"
    # Imported C functions for sockets and name lookup.
    hits=$(nm -u "$exe" 2>/dev/null | grep -E '^_(socket|connect|bind|listen|getaddrinfo|gethostbyname)$')
    [ -n "$hits" ] && report "socket function imported by binary:" && echo "$hits"
    hits=$(otool -L "$exe" 2>/dev/null | grep -E '/(Network|WebKit|CFNetwork|SafariServices)\.framework/')
    [ -n "$hits" ] && report "network framework linked by binary:" && echo "$hits"
    urls=$(strings -a "$exe" | grep -E 'https?://' | grep -vF "$ALLOWED_URL")
    [ -n "$urls" ] && report "URL in binary other than the releases page:" && echo "$urls"
    ent=$(codesign -d --entitlements - "$BINARY" 2>&1 | grep -E 'com\.apple\.security\.network')
    [ -n "$ent" ] && report "network entitlement in signed app:" && echo "$ent"
  fi
fi

if [ $fail -eq 0 ]; then echo "privacy-audit: OK"; fi
exit $fail
