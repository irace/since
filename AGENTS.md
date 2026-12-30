# Repository workflow

Commit and push your work to GitHub before finishing each task unless the user explicitly asks otherwise. Include only changes made for the task and preserve unrelated local work. Verify that the remote branch matches your local commit. If you cannot push safely, report what remains unpushed and why.

## Completion gate

Completed work is not done until the validated task changes are integrated into the upstream repository’s actual default branch (`main` or equivalent), and the remote default is verified to contain the commit or equivalent patch. A local commit, pushed feature branch or open PR alone is not completion. Preserve unrelated user/agent work; commit only intended files, never secrets or generated/runtime data. Respect branch protection and required checks; never force-push or merge unrelated changes. If the user explicitly defers integration or it is blocked, preserve the work and report the exact branch/commit or files, blocker and next step instead of saying done.
