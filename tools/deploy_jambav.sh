#!/bin/bash
# Deploys the server functions to the Jambav org project, leaving the old
# (Pavithra org) project and this checkout's .catalystrc untouched.
#
# Builds a copy under build/jambav-deploy with catalyst/jambav/overrides.json
# merged over each function's catalyst-config.json (secrets are reused from
# those gitignored files, never printed), then deploys it.
#
#   tools/deploy_jambav.sh                 # all six functions
#   tools/deploy_jambav.sh jumble_data     # one function
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT="$ROOT/build/jambav-deploy"
OVR="$ROOT/catalyst/jambav/overrides.json"

rm -rf "$OUT"
mkdir -p "$OUT/functions"
for f in "$ROOT"/catalyst/functions/*/; do
	name="$(basename "$f")"
	rsync -a --exclude test --exclude '*.example.json' "$f" "$OUT/functions/$name/"
done

python3 - "$OUT" "$OVR" <<'EOF'
import json, sys, os
out, ovr = sys.argv[1], json.load(open(sys.argv[2]))
p = ovr["project"]
names = sorted(os.listdir(os.path.join(out, "functions")))
for name in names:
    cfg_path = os.path.join(out, "functions", name, "catalyst-config.json")
    cfg = json.load(open(cfg_path))
    env = cfg.setdefault("deployment", {}).setdefault("env_variables", {})
    env.update(ovr["functions"].get(name, {}))
    json.dump(cfg, open(cfg_path, "w"), indent="\t")
json.dump({"functions": {"targets": names, "ignore": [], "source": "functions"}},
          open(os.path.join(out, "catalyst.json"), "w"), indent=2)
json.dump({
    "defaults": {"project": 1, "env": 1}, "actives": {"project": 1, "env": 1},
    "projects": [{"idx": 1, "id": p["id"], "name": p["name"],
                  "domain": {"id": p["domainId"], "name": p["domain"]},
                  "timezone": "Asia/Kolkata",
                  "env": [{"idx": 1, "id": p["envId"], "name": "Development", "type": 3}]}]
}, open(os.path.join(out, ".catalystrc"), "w"), indent=2)
print("Built", len(names), "functions for project", p["id"])
EOF

cd "$OUT"
ORG="$(python3 -c "import json;print(json.load(open('$OVR'))['project']['org'])")"
PROJECT="$(python3 -c "import json;print(json.load(open('$OVR'))['project']['id'])")"
if [ $# -gt 0 ]; then
	only="$(printf 'functions:%s,' "$@")"
	catalyst deploy --org "$ORG" --project "$PROJECT" --only "${only%,}"
else
	catalyst deploy --org "$ORG" --project "$PROJECT" --only functions
fi
