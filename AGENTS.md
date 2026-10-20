# Sub2API Upgrade Instructions

Before changing or upgrading Sub2API, read:

1. `docs/sub2api/UPGRADE_WORKFLOW.md`
2. `docs/sub2api/CUSTOMIZATIONS.md`
3. `docs/sub2api/DEPLOYMENT_AND_ROLLBACK.md`
4. `docs/sub2api/customization-manifest.json`
5. `docs/sub2api/CURRENT_STATE_20261021.md` (current recovery point)
6. `docs/sub2api/UPGRADE_RECORD_20261020.md` (deployment evidence)

The packaged skill `D:\Codex\.codex\skills\sub2api-upgrade\SKILL.md` mirrors these files and is the entry point for a new agent.

Never run `docker compose down -v`, delete `deploy/postgres_data`, or recreate unrelated Xianyu containers during a Sub2API upgrade.

Upgrade only from a clean candidate worktree. Build first, back up PostgreSQL, replace only the `sub2api` container, then run the hard verification script.
