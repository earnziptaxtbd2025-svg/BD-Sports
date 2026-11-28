#!/usr/bin/env bash
# Scans source (and optionally an APK) for secrets. Supabase ANON key is OK in the app;
# the service_role key and private keys/keystore passwords must NEVER be present.
# Usage: ./scripts/secret_scan.sh <project_dir> [path/to/app-release.apk]
set -u
DIR="${1:-.}"; APK="${2:-}"; found=0
pat_files=(-I -r --exclude-dir=.git --exclude-dir=build --exclude-dir=.dart_tool --exclude-dir=node_modules)
echo "== Source scan =="
grep "${pat_files[@]}" -nE "BEGIN (RSA |EC |OPENSSH )?PRIVATE KEY" "$DIR" && found=1
grep "${pat_files[@]}" -nE "(storePassword|keyPassword)\s*=\s*['\"]?[^$'\" ]+" "$DIR" --include=*.gradle --include=*.kts --include=*.properties --include=*.dart && found=1
grep "${pat_files[@]}" -niE "service_role|sb_secret_" "$DIR" --include=*.dart --include=*.json --include=*.env* --include=*.gradle --include=*.xml --include=*.yaml && found=1
# JWT-looking strings: decode payload and flag role=service_role
check_jwts() {
  python3 - "$@" << 'PY'
import re,sys,base64,json
bad=0
for path in sys.argv[1:]:
    try: data=open(path,'rb').read().decode('latin-1')
    except Exception: continue
    for m in re.findall(r'eyJ[A-Za-z0-9_-]{10,}\.eyJ[A-Za-z0-9_-]{10,}\.[A-Za-z0-9_-]{10,}',data):
        p=m.split('.')[1]; p+='='*(-len(p)%4)
        try: role=json.loads(base64.urlsafe_b64decode(p)).get('role')
        except Exception: continue
        if role=='service_role': print('FOUND service_role JWT in',path); bad=1
print('JWT check: ', 'PROBLEM' if bad else 'ok'); sys.exit(bad)
PY
}
check_jwts $(grep -rIl "eyJ" "${pat_files[@]:1}" "$DIR" 2>/dev/null | head -200) || found=1
for f in "$DIR"/android/key.properties "$DIR"/android/*.jks "$DIR"/android/app/*.jks "$DIR"/*.keystore; do
  [[ -e "$f" ]] && git -C "$DIR" ls-files --error-unmatch "$f" >/dev/null 2>&1 && { echo "FOUND tracked signing file: $f"; found=1; }
done
if [[ -n "$APK" ]]; then
  echo "== APK scan =="; tmp=$(mktemp -d); unzip -q "$APK" -d "$tmp"
  check_jwts $(find "$tmp" -type f | head -2000) || found=1
  grep -rIl -E "service_role|BEGIN (RSA |EC )?PRIVATE KEY" "$tmp" 2>/dev/null && found=1
  rm -rf "$tmp"
fi
[[ $found -eq 0 ]] && echo "RESULT: no secrets found" || echo "RESULT: FINDINGS ABOVE - do not release"
exit $found
