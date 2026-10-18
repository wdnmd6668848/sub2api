# Sub2API Upgrade Instructions

Before changing or upgrading Sub2API, read:

1. `docs/sub2api/UPGRADE_WORKFLOW.md`
2. `docs/sub2api/CUSTOMIZATIONS.md`
3. `docs/sub2api/DEPLOYMENT_AND_ROLLBACK.md`
4. `docs/sub2api/customization-manifest.json`

Never run `docker compose down -v`, delete `deploy/postgres_data`, or recreate unrelated Xianyu containers during a Sub2API upgrade.

Upgrade only from a clean candidate worktree. Build first, back up PostgreSQL, replace only the `sub2api` container, then run the hard verification script.
