#!/bin/bash
# Profile guard (PLAN 5.4, CLAUDE.md hard rules). Fails if a profile's identifiers appear
# outside that profile's folders and the two registries, so the core stays
# grading-system-agnostic and adding a profile stays a self-contained change.
# Usage: Scripts/profile-guard.sh [--root DIR]
set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
while [ $# -gt 0 ]; do
  case "$1" in
    --root) ROOT="$2"; shift 2 ;;
    *) echo "unknown argument: $1" >&2; exit 2 ;;
  esac
done

# The two registries may name every profile.
REGISTRIES='^(SteadyCore/Grading/ProfileRegistry\.swift|Steady/Profiles/ProfileUIRegistry\.swift)$'

fail=0

# guard_profile NAME TERMS KEYS
#   NAME   folder name under */Profiles/ where the profile may be named freely
#   TERMS  extended regex of words that name the profile or its concepts (case-insensitive)
#   KEYS   space-separated key strings the profile stores (catalog, tags, kinds, levels);
#          they are matched as quoted string literals, e.g. "physik"
guard_profile() {
  local name="$1" terms="$2" keys="$3"
  local allowed="^(SteadyCore|SteadyTests|Steady)/Profiles/${name}/"
  local quoted=""
  for k in $keys; do
    quoted="${quoted:+$quoted|}${k//./\\.}"
  done
  local pattern="$terms"
  [ -n "$quoted" ] && pattern="$pattern|\"($quoted)\""
  while IFS= read -r f; do
    local rel="${f#"$ROOT"/}"
    [[ "$rel" =~ $allowed ]] && continue
    [[ "$rel" =~ $REGISTRIES ]] && continue
    local hits
    hits=$(grep -niE "$pattern" "$f" 2>/dev/null)
    if [ -n "$hits" ]; then
      echo "FAIL: $name identifier outside its profile folder: $rel"
      echo "$hits"
      fail=1
    fi
  done < <(find "$ROOT/SteadyCore" "$ROOT/Steady" "$ROOT/SteadyTests" -name '*.swift' -type f 2>/dev/null)
}

# Abitur Baden-Wuerttemberg. Keep KEYS in sync with SteadyCore/Profiles/AbiturBW/AbiturBWKeys.swift
# (checked by AbiturBWGuardTests). Generic words ("test", "other", "none") are not listed.
guard_profile AbiturBW \
  'AbiturBW|Abitur|Leistungsfach|Leistungsf.cher|Basisfach|Basisf.cher|Kurshalbjahr|Halbjahr|Wahlbereich|Block I\b|Klausur|Gesamtqualifikation|AGVO|Aufgabenfeld|Lernleistung' \
  'lf basis wahl
   klausur gfs abi.written abi.kommunikation abi.practical abi.oral abi.oral.additional abi.oral.practical
   af1 af2 af3 pflicht fremdsprache fremdsprache-spaet naturwissenschaft nwt-informatik kunst-musik
   deutsch mathematik geschichte geo-gk sport lut wirtschaft max2courses
   englisch franzoesisch latein griechisch spanisch italienisch russisch
   spanisch.spaet italienisch.spaet russisch.spaet bildende-kunst musik vk-sprache literatur-theater
   geographie gemeinschaftskunde religion.ev religion.kath ethik philosophie psychologie
   physik chemie biologie nwt informatik vk-mathematik darstellende-geometrie astronomie geologie
   seminarkurs'

if [ $fail -eq 0 ]; then echo "profile-guard: OK"; fi
exit $fail
