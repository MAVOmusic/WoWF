# Mandatory Git workflow

Before starting a new task, inspect the current branch, working tree, outgoing commits, and any pull request for this branch. Do not begin unrelated work while prior work is uncommitted, unpushed, or awaiting merge: finish and verify that work first.

For every completed change, build and verify the relevant release ZIP (for Mavo Addondon, use `python3 scripts/build_addon_zip.py --addon MavoAddondon`), then commit to the current Arena branch, push only that branch, open a pull request from it, and merge the pull request. Never switch or rename branches. Use the explicit PR number with `gh pr merge <number> --merge` (or another explicitly chosen merge strategy); do not use `--auto`. If authentication or repository policy blocks an operation, explain the blocker rather than claiming it succeeded.
