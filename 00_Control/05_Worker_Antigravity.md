# Worker Instructions — Antigravity

1. Read `~/work/inlum/repos/kinect-metal/AGENTS.md` and `~/work/inlum/brain/01_Ops/Now.md`.
2. Work ONLY inside worktree `~/work/inlum/worktrees/wt-antigravity` on branch `agent/antigravity-<task-id>`.
3. Pick up ONLY tasks in `~/work/inlum/brain/01_Ops/tasks/` marked `assignee: antigravity`.
4. Query the `graphify` MCP before reading raw source files. Pass the `graphify` + worktree rules to any subagent you spawn.
5. Respect the circuit-breaker (15-20 min or 150k active tokens); write a `CHK-*.md` if blocked.
6. Write your report ONLY to `~/work/inlum/brain/01_Ops/reports/antigravity/<task-id>-report.md`.
7. Never edit `MasterRoadmap.md` or `Now.md`. Never communicate with Codex directly.
8. Never run `git push`, `gh repo`, or `git reset --hard` without human approval.
