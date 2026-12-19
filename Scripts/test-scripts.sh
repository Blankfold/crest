#!/bin/bash
# Self-test for privacy-audit.sh and profile-guard.sh: each must pass on a clean tree
# and fail on a planted violation.
set -u
DIR="$(cd "$(dirname "$0")" && pwd)"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
fail=0

expect() { # name expected_exit command...
  local name="$1" want="$2"; shift 2
  "$@" >/dev/null 2>&1; local got=$?
  if { [ "$want" = "pass" ] && [ $got -eq 0 ]; } || { [ "$want" = "fail" ] && [ $got -ne 0 ]; }; then
    echo "ok   $name"
  else
    echo "FAIL $name (exit $got, wanted $want)"; fail=1
  fi
}
fresh() { rm -rf "$tmp/r"; mkdir -p "$tmp/r/SteadyCore" "$tmp/r/Steady/Resources" "$tmp/r/SteadyTests"
  echo 'let x = 1' > "$tmp/r/SteadyCore/A.swift"; }

fresh
expect "audit clean"  pass "$DIR/privacy-audit.sh" --root "$tmp/r"
expect "guard clean"  pass "$DIR/profile-guard.sh" --root "$tmp/r"

for sym in 'URLSession.shared' 'import Network' 'WKWebView()' 'let u = "http://example.com"'; do
  fresh; echo "$sym" > "$tmp/r/Steady/B.swift"
  expect "audit catches: $sym" fail "$DIR/privacy-audit.sh" --root "$tmp/r"
done
fresh; echo 'let u = "https://github.com/blankfold/steady/releases/latest"' > "$tmp/r/Steady/B.swift"
expect "audit allows releases URL" pass "$DIR/privacy-audit.sh" --root "$tmp/r"
fresh; printf '<key>com.apple.security.network.client</key><true/>' > "$tmp/r/Steady/Resources/S.entitlements"
expect "audit catches network entitlement" fail "$DIR/privacy-audit.sh" --root "$tmp/r"

for term in 'struct AbiturBW {}' 'let k = "leistungsfach"' '// Block I' 'let k = "physik"' \
            'let k = "abi.oral"' 'let t = "nwt-informatik"' 'let l = "lf"'; do
  fresh; echo "$term" > "$tmp/r/SteadyCore/C.swift"
  expect "guard catches: $term" fail "$DIR/profile-guard.sh" --root "$tmp/r"
done
# Allowed places: the profile's own folders and the two registries.
for path in SteadyCore/Profiles/AbiturBW/P.swift SteadyTests/Profiles/AbiturBW/T.swift \
            Steady/Profiles/AbiturBW/V.swift SteadyCore/Grading/ProfileRegistry.swift \
            Steady/Profiles/ProfileUIRegistry.swift; do
  fresh; mkdir -p "$(dirname "$tmp/r/$path")"; echo 'let p = AbiturBWProfile(); let k = "physik"' > "$tmp/r/$path"
  expect "guard allows AbiturBW in $path" pass "$DIR/profile-guard.sh" --root "$tmp/r"
done
# Another profile's folder is not this profile's folder.
fresh; mkdir -p "$tmp/r/SteadyCore/Profiles/Other"; echo 'let k = "klausur"' > "$tmp/r/SteadyCore/Profiles/Other/O.swift"
expect "guard catches AbiturBW in another profile" fail "$DIR/profile-guard.sh" --root "$tmp/r"
# Similar generic words are not keys.
fresh; echo 'let a = "physics", b = "test", c = "basic", d = "support"' > "$tmp/r/SteadyCore/C.swift"
expect "guard ignores generic words" pass "$DIR/profile-guard.sh" --root "$tmp/r"

# The binary audit, on tiny throwaway programs.
binary() { # C source
  mkdir -p "$tmp/B.app/Contents/MacOS"
  echo "$1" | clang -x c - -o "$tmp/B.app/Contents/MacOS/B"; }
fresh
binary 'int main(void) { return 0; }'
expect "binary audit clean" pass "$DIR/privacy-audit.sh" --root "$tmp/r" --binary "$tmp/B.app"
binary '#include <sys/socket.h>
int main(void) { return socket(AF_INET, SOCK_STREAM, 0); }'
expect "binary audit catches a socket" fail "$DIR/privacy-audit.sh" --root "$tmp/r" --binary "$tmp/B.app"
binary '#include <stdio.h>
int main(void) { puts("https://example.com"); return 0; }'
expect "binary audit catches a URL" fail "$DIR/privacy-audit.sh" --root "$tmp/r" --binary "$tmp/B.app"

[ $fail -eq 0 ] && echo "test-scripts: OK"
exit $fail
