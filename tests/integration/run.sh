#!/usr/bin/env bash
# Integration test of the module against a real Scaleway project (terraform-testing).
#
#   MODE=owner tests/integration/run.sh   owner keys (SCW_ACCESS_KEY, SCW_SECRET_KEY)
#   MODE=least tests/integration/run.sh   least-privilege keys; prints SKIPPED when
#                                         SCW_ACCESS_KEY_LEAST / SCW_SECRET_KEY_LEAST are unset
#   MODE=complete tests/integration/run.sh   examples/complete (VPC, private network, private
#                                         API; smallest sizes): apply, server-side assertions,
#                                         empty second plan, destroy (billed, `mise run test-examples`)
#
# Environment:
#   SCW_DEFAULT_PROJECT_ID   project in which everything is created (required)
#   RUN_SUFFIX               optional, default CI_PIPELINE_ID or the epoch
#
# Flow: apply a lean one-node deployment, assert server-side with the scw CLI,
# prove the generated password works with one credentialed call, require an
# empty second plan, destroy, then LIST (never delete) what is left under the
# prefix tfmod-opensearch-it-<suffix>. Everything is destroyed on exit, also on
# failure, INT and TERM; a failed destroy fails the run and prints the listing.
#
# The admin password lands in the state (the provider has no write-only
# argument, DEVIATION(terraform-security)); the run proves it appears in no
# captured stdout, stderr, plan or show output. It is generated at run time,
# handed to tofu only as TF_VAR_admin_user_password and never put in a command
# line. Output of every tool goes to files in a private temp directory.
set -euo pipefail
set +x

mode=${MODE:?set MODE to owner, least or complete}
case $mode in
  owner | complete) ;;
  least)
    if [ -z "${SCW_ACCESS_KEY_LEAST:-}" ] || [ -z "${SCW_SECRET_KEY_LEAST:-}" ]; then
      echo "integration[least]: SKIPPED, SCW_ACCESS_KEY_LEAST / SCW_SECRET_KEY_LEAST are not set (TESTING.md)"
      exit 0
    fi
    export SCW_ACCESS_KEY=$SCW_ACCESS_KEY_LEAST SCW_SECRET_KEY=$SCW_SECRET_KEY_LEAST
    ;;
  *)
    echo "integration[$mode]: FAIL: MODE must be owner, least or complete" >&2
    exit 1
    ;;
esac
: "${SCW_ACCESS_KEY:?set SCW_ACCESS_KEY}" "${SCW_SECRET_KEY:?set SCW_SECRET_KEY}"
: "${SCW_DEFAULT_PROJECT_ID:?set SCW_DEFAULT_PROJECT_ID}"
export SCW_ACCESS_KEY SCW_SECRET_KEY SCW_DEFAULT_PROJECT_ID
export SCW_DEFAULT_REGION=fr-par

root=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
dir=$root/tests/integration
[ "$mode" != complete ] || dir=$root/examples/complete
suffix=$(printf '%s' "${RUN_SUFFIX:-${CI_PIPELINE_ID:-$(date +%s)}}" | tr -c 'a-z0-9' '-' | sed 's/-*$//')
prefix=tfmod-opensearch-it-$suffix
work=$(mktemp -d)
chmod 700 "$work"
state=$work/terraform.tfstate
export TF_IN_AUTOMATION=1 TF_INPUT=0 TF_DATA_DIR=$work/.terraform TF_VAR_suffix=$suffix

# Random, 28 characters, every character class (S5).
password="Aa1!$(head -c 48 /dev/urandom | base64 | tr -dc 'A-Za-z0-9' | head -c 24)"
export TF_VAR_admin_user_password=$password
if [ "$mode" = complete ]; then
  # examples/complete at the smallest sizes; a plain prefix, run-unique names.
  export TF_VAR_name_prefix=$prefix TF_VAR_tags='["purpose=module-test"]' TF_VAR_node_count=1
  export TF_VAR_node_type=SEARCHDB-SHARED-2C-8G TF_VAR_volume='{ type = "sbs_5k", size_in_gb = 5 }'
fi
secret_file=$work/.secret
printf '%s' "$password" >"$secret_file"
chmod 600 "$secret_file"
unset password

log() { echo "integration[$mode]: $*"; }
fail() {
  echo "integration[$mode]: FAIL: $*" >&2
  exit 1
}

# Prints a captured file without any line holding the password.
show_redacted() { grep -vF -f "$secret_file" "$1" >&2 || true; }

# Runs a command with all output captured to $work/$1.txt; on failure prints
# the redacted capture.
capture() {
  local name=$1
  shift
  "$@" >"$work/$name.txt" 2>&1 || {
    show_redacted "$work/$name.txt"
    fail "$name failed"
  }
}

tofu_() { tofu -chdir="$dir" "$@"; }

# Lists the deployments and private networks left under the prefix; prints them.
list_leftovers() {
  local out=$work/leftovers.txt
  : >"$out"
  scw searchdb deployment list region=fr-par name="$prefix" -o json 2>>"$out" |
    python3 -I -c '
import json, sys
for d in json.load(sys.stdin):
    if d["name"].startswith(sys.argv[1]):
        print("deployment %s %s" % (d["id"], d["name"]))' "$prefix" >>"$out" || true
  scw vpc private-network list region=fr-par name="$prefix" -o json 2>>"$out" |
    python3 -I -c '
import json, sys
for n in json.load(sys.stdin):
    if n["name"].startswith(sys.argv[1]):
        print("private-network %s %s" % (n["id"], n["name"]))' "$prefix" >>"$out" || true
  grep -E '^(deployment|private-network) ' "$out" || true
}

applied=false
cleaned=false
cleanup() {
  local rc=$?
  trap - EXIT INT TERM
  if ! $cleaned; then
    cleaned=true
    if $applied || [ -f "$state" ]; then
      log "destroying"
      if ! tofu_ destroy -no-color -auto-approve -state="$state" >"$work/destroy.txt" 2>&1; then
        show_redacted "$work/destroy.txt"
        echo "integration[$mode]: destroy failed; state kept in $work; delete the resources named $prefix* by hand. Leftovers:" >&2
        list_leftovers >&2
        exit 1
      fi
    fi
    local left
    left=$(list_leftovers)
    if [ -n "$left" ]; then
      echo "integration[$mode]: leftovers under $prefix:" >&2
      echo "$left" >&2
      rm -rf "$work"
      exit 1
    fi
    log "no leftover under $prefix"
  fi
  rm -rf "$work"
  [ "$rc" -ne 0 ] || log "PASS"
  exit "$rc"
}
trap cleanup EXIT
# An interruption exits non-zero, so cleanup never reports PASS after one.
trap 'exit 130' INT
trap 'exit 143' TERM

capture init tofu_ init -no-color -input=false

# Plan to a file: no password in the human-readable output.
capture plan tofu_ plan -no-color -out="$work/plan.bin" -state="$state"
capture show tofu_ show -no-color "$work/plan.bin"
log "planned"

applied=true
capture apply tofu_ apply -no-color -auto-approve -state="$state" "$work/plan.bin"
log "applied"

deployment_ref=$(tofu_ output -state="$state" -raw deployment_id)
deployment_id=${deployment_ref#*/}
scw searchdb deployment get deployment-id="$deployment_id" region=fr-par -o json >"$work/deployment.json"
if [ "$mode" = complete ]; then
  python3 -I -c '
import json, sys
d = json.load(open(sys.argv[1]))
assert d["status"] == "ready", "status %s" % d["status"]
assert d["node_count"] == 1, "node_count %s" % d["node_count"]
assert "purpose=module-test" in d["tags"], "tags %s" % d["tags"]
api = [e for e in d["endpoints"] if any(s["name"] in ("api", "api-opensearch") for s in e["services"])]
assert api, "no API endpoint"
assert all(e.get("public") is None for e in api), "the API endpoint is public"
assert all(e.get("private_network") for e in api), "the API endpoint is not on a private network"' \
    "$work/deployment.json" || fail "server-side deployment assertions"
  tofu_ output -state="$state" -json private_endpoint | python3 -I -c 'import json,sys; e=json.load(sys.stdin); assert e["host"] and e["port"] == 9200' || fail "private_endpoint output"
  log "deployment is ready with its API on the private network only"
else
  python3 -I -c '
import json, sys
d = json.load(open(sys.argv[1]))
name, = sys.argv[2:]
assert d["name"] == name, "name %s" % d["name"]
assert d["status"] == "ready", "status %s" % d["status"]
assert d["version"] == "2.0", "version %s" % d["version"]
assert d["node_type"] == "SEARCHDB-SHARED-2C-8G", "node_type %s" % d["node_type"]
assert d["node_count"] == 1, "node_count %s" % d["node_count"]
assert d["volume"]["type"] == "sbs_5k" and int(d["volume"]["size_bytes"]) == 5 * 10**9, "volume %s" % d["volume"]
assert "purpose=module-test" in d["tags"], "tags %s" % d["tags"]
# the API returns "public": {} for a public endpoint, so test for presence, not truthiness
public = [e for e in d["endpoints"] if e.get("public") is not None]
assert any(s["name"] in ("api", "api-opensearch") for e in public for s in e["services"]), "public API endpoint"' \
    "$work/deployment.json" "$prefix" || fail "server-side deployment assertions"
fi
[ "$mode" = complete ] || log "deployment is ready with the expected version, node type, count, volume, tags and a public API endpoint"

if [ "$mode" != complete ]; then
  # One credentialed call: proves the user and password exist. The credentials
  # are read from stdin, never from an argument list or the environment of curl.
  # The endpoint output is { host, port }: the API returns a bare host name.
  api_url=$(tofu_ output -state="$state" -json public_endpoint | python3 -I -c '
import json, sys
e = json.load(sys.stdin)
print("https://%s:%s" % (e["host"], e["port"]))')
  health() {
    {
      printf 'user = "it_admin:'
      cat "$secret_file"
      printf '"\n'
    } |
      curl --config - --silent --show-error --fail --max-time 20 "${api_url%/}/_cluster/health" >"$work/health.json" 2>"$work/health.err"
  }
  ok=false
  for try in $(seq 1 60); do
    if health; then
      ok=true
      break
    fi
    [ "$try" -lt 60 ] && sleep 10
  done
  $ok || {
    show_redacted "$work/health.err"
    fail "the admin credentials do not work on the public endpoint"
  }
  python3 -I -c 'import json,sys; assert json.load(open(sys.argv[1]))["status"] in ("green", "yellow")' "$work/health.json" || fail "cluster health"
  log "the admin credentials work on the public endpoint"
fi

# Empty second plan (a changed password input is ignored by design).
rc=0
tofu_ plan -no-color -detailed-exitcode -state="$state" >"$work/plan2.txt" 2>&1 || rc=$?
[ "$rc" -eq 0 ] || {
  show_redacted "$work/plan2.txt"
  fail "second plan is not empty (exit $rc)"
}
log "second plan empty"

# S1: the password is expected in the state, so prove it stays out of every
# captured stdout, stderr, plan and show text.
if grep -rlF -f "$secret_file" "$work" --include='*.txt' --include='*.json' --include='*.err' >"$work/leaks.lst" 2>/dev/null && [ -s "$work/leaks.lst" ]; then
  fail "the admin password appears in a captured output: $(sed "s#$work/##" "$work/leaks.lst" | tr '\n' ' ')"
fi
log "the admin password appears in no captured output"
