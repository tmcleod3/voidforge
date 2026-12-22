# Security Policy

## Reporting a Vulnerability

If you discover a security vulnerability in VoidForge, please report it responsibly.

**Do NOT open a public GitHub issue for security vulnerabilities.**

Instead, please email the maintainer directly or use GitHub's [private vulnerability reporting](https://github.com/tmcleod3/voidforge/security/advisories/new).

Include:
- Description of the vulnerability
- Steps to reproduce
- Potential impact
- Suggested fix (if you have one)

You will receive a response within 48 hours acknowledging receipt.

## Scope

VoidForge v24 is shell scripts, markdown and Claude Code hooks that run on your machine. Security issues include:
- **Guard hook bypass** (`plugins/voidforge/hooks/guard.sh`): a data-loss command it is meant to ask about that runs without a prompt.
- **Campaign integrity** (`plugins/voidforge-campaign/`): an agent approving its own `done_when` checks, acknowledging its own block, or editing the ledger without a human prompt.
- **Command injection** in `vf-check`, `vf-mission`, the skill helper scripts, or the hooks, through file names, file contents or hook input.
- **Unexpected writes**: `vf-install`, `unhook-v23.sh` or `debrief.sh` writing, replacing or deleting anything outside what their headers say they touch.
- **Lesson content** that would steer an agent into an unsafe action.

Out of scope:
- Issues in projects built with VoidForge (those are yours).
- The v23 code under `archive/v23/`, which is no longer maintained.
- Anything that requires the attacker to already control your shell or your Claude Code settings.

## Supported Versions

| Version | Supported |
|---------|-----------|
| 24.x | Yes |
| < 24 | No (archived at tag `v23-final`) |
