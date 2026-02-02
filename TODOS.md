# TODOs

## Completed

- [x] **Add test coverage for new commands** (M, High) — PR #26
- [x] **Add session resume** (S, Medium) — PR #25
- [x] **Reduce jq hard dependency** (M, Medium) — PR #25
- [x] **Add retry/recovery for failed pane operations** (M, High) — PR #28
- [x] **Add completion callback on workflow finish** (S, Medium) — PR #27

## Next Up

- [x] **Fix shellcheck in qa script** (S, High) — added `-x` flag and all lib files to shellcheck targets; added `scripts/test` runner — PR #34
- [x] **GitHub Actions CI workflow** (S, High) — already existed at `.github/workflows/qa.yml`; passing on main
- [x] **Interactive recipe builder `wizard recipe create`** (S, High) — already implemented in `commands/recipe.sh`
- [x] **Launch filters `--filter-has-file` / `--filter-branch`** (S, High) — already implemented in `commands/launch.sh`
- [ ] **Split `recipe.sh` (703 LOC) into focused modules** (M, Medium) — extract worktree helpers and subcommands to reduce file size below 500 LOC
