# Contributing to VoidForge

VoidForge v24 is a corpus of production failure lessons plus a little machinery to deliver them. Contributions that grow the corpus or the checks are welcome. Contributions that grow the machinery need a measured reason.

## Add a lesson

1. Open a "Lesson" issue (template provided) or a PR editing `plugins/voidforge/rules/<area>.md`.
2. Use the format the other lessons use: `### VF-NN · title`, then **Trigger**, **Symptom**, **Fix**, **Source** (required) and **Verify**, **Not this**, **Check** (when known).
3. The trigger must be narrow: a command, file pattern or code shape. "Be careful with deploys" is not a lesson.
4. Describe the context generically. No hostnames, IPs, emails, org names or secrets.
5. `bash tools/lint.sh && bash tests/run.sh` must pass.

## Add a check

A check is a POSIX-ish bash script in `plugins/voidforge/checks/`, with an `# about:` line naming its lesson. It exits 0 for pass, 1 for fail and 2 for skipped, and calls `vf_fired` on failure. Checks run on people's machines before deploys, so they make no network calls except to a URL the user passes, write nothing outside a temp dir, and get reviewed as code. Add tests to `tests/run.sh`, including a case that must fail.

## Hard rules for machinery

- The guard hook stays stateless, fails open and stays under 80 lines.
- The always-on description text stays under ~1k tokens; `tools/lint.sh` enforces this.
- A friction report about VoidForge itself is fixed by deleting or simplifying first.
