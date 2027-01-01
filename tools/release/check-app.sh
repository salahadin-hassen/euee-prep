#!/usr/bin/env bash
# The checks an app release needs (docs/release-process.md, section 5): analyze
# and every Flutter test, on the machine that builds the bundle. CI has no
# assets/trial (private text), so it leaves those tests out; this does not
# pass when a single test was skipped.
#
#   bash tools/release/check-app.sh
set -uo pipefail
cd "$(dirname "$0")/../.."
fail() { echo "NOT READY: $*" >&2; exit 1; }

[ -n "$(find assets/trial -type f -print -quit 2>/dev/null)" ] ||
  fail "assets/trial is empty; see \"Before any build\" in docs/release-process.md"

work="$(mktemp -d)"; trap 'rm -rf "$work"' EXIT
flutter analyze --no-fatal-infos || fail "flutter analyze found problems"

# Two halves at once: each file runs in one of them.
find test -name '*_test.dart' | LC_ALL=C sort |
  awk -v d="$work" '{ print > (d "/" (NR % 2 ? "a" : "b")) }'
pids=()
for half in a b; do
  # shellcheck disable=SC2046
  flutter test --no-pub --concurrency=3 --file-reporter "json:$work/$half.json" \
    $(cat "$work/$half") > "$work/$half.log" 2>&1 & pids+=($!)
done
bad=0
for pid in "${pids[@]}"; do wait "$pid" || bad=1; done

python3 -I - "$work/a.json" "$work/b.json" <<'PY' || bad=1
import json, sys
names, passed, skipped, failed, finished = {}, 0, [], [], 0
for path in sys.argv[1:]:
    for line in open(path):
        e = json.loads(line)
        if e["type"] == "testStart":
            names[path, e["test"]["id"]] = e["test"]["name"]
        elif e["type"] == "done":
            finished += 1
        elif e["type"] == "testDone":
            name = names[path, e["testID"]]
            if e["result"] != "success": failed.append(name)
            elif e["skipped"]: skipped.append(name)
            elif not e["hidden"]: passed += 1
print(f"{passed} passed, {len(skipped)} skipped, {len(failed)} failed")
for kind, names in ("skipped", skipped), ("failed", failed):
    for name in names: print(f"  {kind}: {name}")
sys.exit(bool(skipped or failed or finished != len(sys.argv) - 1 or not passed))
PY
[ "$bad" = 0 ] || { grep -ah "\[E\]" "$work"/*.log | sort -u | head -20; fail "the tests above"; }
echo "app checks passed"
