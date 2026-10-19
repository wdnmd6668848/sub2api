#!/usr/bin/env bash
set -euo pipefail

# Read-only audit for a Sub2API candidate source tree.
SOURCE_ROOT="${1:-}"
TARGET_TAG="${2:-v0.2.17}"
MANIFEST="${MANIFEST:-$SOURCE_ROOT/docs/sub2api/customization-manifest.json}"
EXPECTED_TAG_OBJECT="${EXPECTED_TAG_OBJECT:-6d6c4e701a463dcf83c261e8428e93423d6c0b3e}"
EXPECTED_COMMIT="${EXPECTED_COMMIT:-060d0160417782cd962a0c7f460f6cd4565d4916}"

if [[ -z "$SOURCE_ROOT" || ! -d "$SOURCE_ROOT" ]]; then
  printf "Usage: %s <candidate-source-root> [target-tag]\n" "$0" >&2
  exit 2
fi
if [[ ! -f "$MANIFEST" ]]; then
  printf "[FAIL] manifest missing: %s\n" "$MANIFEST" >&2
  exit 1
fi
if ! command -v git >/dev/null 2>&1; then
  printf "[FAIL] git is required\n" >&2
  exit 1
fi

failures=0
ok(){ printf "[OK] %s\n" "$1"; }
fail(){ printf "[FAIL] %s\n" "$1"; failures=$((failures + 1)); }
note(){ printf "[INFO] %s\n" "$1"; }
section(){ printf "\n== %s ==\n" "$1"; }

section "Repository and target"
if git -C "$SOURCE_ROOT" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  ok "git worktree: $SOURCE_ROOT"
else
  fail "not a git worktree: $SOURCE_ROOT"
  exit 1
fi
actual_commit="$(git -C "$SOURCE_ROOT" rev-parse --verify "${TARGET_TAG}^{}" 2>/dev/null || true)"
if [[ "$actual_commit" == "$EXPECTED_COMMIT" ]]; then
  ok "target tag resolves to expected commit: $actual_commit"
else
  fail "target commit mismatch: got ${actual_commit:-missing}, expected $EXPECTED_COMMIT"
fi
actual_tag_object="$(git -C "$SOURCE_ROOT" rev-parse --verify "${TARGET_TAG}" 2>/dev/null || true)"
if [[ "$actual_tag_object" == "$EXPECTED_TAG_OBJECT" ]]; then
  ok "annotated tag object matches: $actual_tag_object"
else
  fail "tag object mismatch: got ${actual_tag_object:-missing}, expected $EXPECTED_TAG_OBJECT"
fi
if git -C "$SOURCE_ROOT" merge-base --is-ancestor "$EXPECTED_COMMIT" HEAD 2>/dev/null; then
  ok "candidate contains target commit"
else
  fail "candidate does not contain target commit"
fi
if [[ -n "$(git -C "$SOURCE_ROOT" status --porcelain --untracked-files=no)" ]]; then
  note "tracked working-tree changes present; candidate must be committed and recorded before production switch"
fi

if ! command -v node >/dev/null 2>&1 && ! command -v python3 >/dev/null 2>&1; then
  printf "[FAIL] node or python3 is required for manifest parsing\n" >&2
  exit 1
fi
manifest_json(){
  if command -v node >/dev/null 2>&1; then
    node -e "$1" "$MANIFEST"
  elif command -v python3 >/dev/null 2>&1; then
    python3 -c "$2" "$MANIFEST"
  else
    return 1
  fi
}

section "Manifest"
mapfile -t required_ids < <(manifest_json "const a=require(process.argv[1]);for(const x of a)if([\"local_required\",\"deployment_required\"].includes(x.status))console.log(x.id)" "import json,sys; a=json.load(open(sys.argv[1])); print(chr(10).join(x[\"id\"] for x in a if x.get(\"status\") in (\"local_required\",\"deployment_required\")))")
mapfile -t source_paths < <(manifest_json "const a=require(process.argv[1]);for(const x of a)for(const p of (x.source_paths||[]))console.log(p)" "import json,sys; a=json.load(open(sys.argv[1])); print(chr(10).join(p for x in a for p in (x.get(\"source_paths\") or [])))")
note "required behavior entries: ${#required_ids[@]}"
note "source paths to inspect: ${#source_paths[@]}"
for id in "${required_ids[@]}"; do ok "manifest behavior declared: $id"; done
unresolved="$(manifest_json "const a=require(process.argv[1]);const r=a.filter(x=>[\"local_required\",\"deployment_required\",\"upgrade_gate\",\"deployment_gate\"].includes(x.status)&&!x.replay_evidence);if(r.length)console.log(r.map(x=>x.id).join(\", \"));" "import json,sys; a=json.load(open(sys.argv[1])); r=[x[\"id\"] for x in a if x.get(\"status\") in (\"local_required\",\"deployment_required\",\"upgrade_gate\",\"deployment_gate\") and not x.get(\"replay_evidence\")]; print(\", \".join(r))")"
if [[ -n "$unresolved" ]]; then note "pending replay evidence: $unresolved"; fi
manifest_count="${#required_ids[@]}"
if (( manifest_count < 10 )); then fail "manifest unexpectedly small: $manifest_count required entries"; else ok "manifest required-entry count: $manifest_count"; fi

if [[ "${REQUIRE_REPLAY_EVIDENCE:-false}" == "true" && -n "$unresolved" ]]; then
  fail "required replay evidence still unresolved: $unresolved"
fi
for rel in "${source_paths[@]}"; do
  case "$rel" in
    "live "*) note "live environment evidence required: $rel" ;;
    *) if [[ "$rel" == docs/* ]]; then if [[ -e "$SOURCE_ROOT/$rel" ]]; then ok "supporting document exists: $rel"; else note "supporting document not replayed: $rel"; fi; elif [[ -e "$SOURCE_ROOT/$rel" ]]; then ok "source exists: $rel"; else fail "source missing: $rel"; fi ;;
  esac
done

section "Evidence documents"
for rel in docs/sub2api/EVIDENCE_INDEX.md docs/sub2api/CUSTOMIZATION_AUDIT_20261019.md docs/sub2api/CANDIDATE_REPLAY_RUNBOOK.md docs/sub2api/UPGRADE_WORKFLOW.md docs/sub2api/CUSTOMIZATIONS.md docs/sub2api/REPLAY_LEDGER_v0.2.17.md docs/sub2api/DEPLOYMENT_AND_ROLLBACK.md docs/sub2api/TAKEOVER_DRILL.md docs/sub2api/CANDIDATE_VERIFICATION_20261019.md; do
  if [[ -e "$SOURCE_ROOT/$rel" ]]; then ok "evidence document present: $rel"; else fail "evidence document missing: $rel"; fi
done

section "Known behavior anchors"
check_text(){ local file="$1" needle="$2" label="$3"; if [[ -f "$SOURCE_ROOT/$file" ]] && grep -Fq "$needle" "$SOURCE_ROOT/$file"; then ok "$label"; else fail "$label ($file)"; fi; }
check_text backend/internal/service/image_generation_intent.go "生图专用-GPT-image2" "strict image group gate"
check_text backend/internal/service/video_result_cache.go "videoResultCacheLimit" "video result cache limit"
check_text backend/internal/handler/image_history_handler.go "imageHistoryLimit" "image history retention"
check_text backend/internal/config/config.go "media-src 'self' blob: data: https:" "media CSP"
check_text backend/internal/repository/account_repo.go "SetSchedulable(true)" "account recovery schedulable"
check_text frontend/src/views/admin/SettingsView.vue "image_studio_model_priority" "image model priority admin UI"
check_text frontend/src/views/user/ImageStudioView.vue "model priority" "image studio uses gateway model priority"
check_text frontend/src/views/user/VideoStudioView.vue "/v1/videos/generations" "video gateway endpoint"
check_text frontend/src/router/index.ts "'/image-studio'" "image studio route"
check_text frontend/src/router/index.ts "'/video-studio'" "video studio route"
check_text frontend/src/router/index.ts "'/image-canvas'" "image canvas route"
check_text backend/internal/service/image_studio_models.go "gpt-image-2.5" "image model default fallback"

section "Target migrations"
for rel in backend/migrations/242_group_i18n.sql backend/migrations/242_drop_platform_check_constraints.sql backend/migrations/243_gemini_cached_contents.sql backend/migrations/244_gemini_cached_contents_channel_usage.sql backend/migrations/245_gemini_cached_contents_mutation_lease.sql; do
  if [[ -e "$SOURCE_ROOT/$rel" ]]; then ok "target migration retained: $rel"; else fail "target migration missing: $rel"; fi
done

section "Result"
printf "Audit failures: %d\n" "$failures"
if (( failures > 0 )); then
  printf "Do not build or deploy this candidate until every failure is resolved.\n" >&2
  exit 1
fi
printf "Static candidate audit passed. Runtime and production checks are still required.\n"
