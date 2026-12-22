# Lens: contracts and consumer tracing

Most escaped bugs sit between two files that each look correct.

- For every value the diff **produces** (a URL or key prefix, response shape, error code or message, event or job payload, a new error kind or flag), find its consumers with grep and confirm they accept exactly that. Examples: an upload key prefix the proxy refuses, a specific server error the UI replaces with a generic one (VF-40).
- For every new signal a consumer reacts to, find the **production producer** that emits it on a live path. If its only producers are tests or unimported code, that is a finding (VF-39).
- For every changed function signature (sync → async, a new required param, a changed return shape), grep all call sites and tests.
- Schemas and examples agree: a Zod schema against the prompt example (VF-48), an OpenAPI schema against the handler, a mock against the real class (VF-46).
- Tests that cannot fail: assertions on their own output, unreachable branches, a gate nobody has seen go red (VF-38). Name the planted change that would prove it.
- Repro preference: a grep showing the mismatch on both sides, or a test that drives the real path.
