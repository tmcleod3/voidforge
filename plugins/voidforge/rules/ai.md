---
paths:
  - "**/*prompt*"
  - "**/prompts/**"
  - "**/ai/**"
  - "**/llm/**"
  - "**/*llm*"
  - "**/agents/**/*.ts"
  - "**/agents/**/*.py"
  - "**/agents/**/*.js"
  - "**/*openai*"
  - "**/*anthropic*"
  - "**/*claude*.ts"
  - "**/*claude*.py"
  - "**/*claude*.js"
---

# VoidForge field lessons: LLM features

### VF-47 · The model emits intent; deterministic code binds identity
- **Trigger:** an LLM output that names catalog entities (sets, products, users, rows) used for lookup.
- **Symptom:** a substring match on the model's free text returns a mash-up. "All of the 151 set" matched four languages and dropped the chase cards.
- **Fix:** the model returns an intent field (`setQuery: "151"`). An alias map plus ranking rules resolve that to a real ID. The catalog is the source of truth.
- **Source:** FR #374.

### VF-48 · Prompt examples and output schemas drift apart
- **Trigger:** changing a Zod or JSON schema that validates model output, or the prompt that shows the example output.
- **Symptom:** every response fails validation silently. The example shows `"threads": []` while the schema requires five fields per thread.
- **Fix:** generate the prompt example from the schema, or add a test that validates the example against it.
- **Source:** FR #299.

### VF-49 · LLM-produced IDs are labels, not keys
- **Trigger:** deduplicating or updating records using an ID the model wrote.
- **Symptom:** duplicates and overwritten rows, because the model renumbers or reuses IDs between calls.
- **Fix:** key on a content hash or a server-assigned ID, and treat the model's ID as display text.
- **Source:** pattern `llm-state-dedup.ts`.

### VF-50 · Statistical code can pass tests that assert the bug
- **Trigger:** significance tests, bandits, scoring or forecasting code.
- **Symptom:** green tests and wrong math. The control was the worst variant, the CDF was used as confidence, and a timeout was shorter than the job.
- **Fix:** test against known-good values computed independently (a textbook example, scipy), not against the function's own output.
- **Source:** LEARNINGS "Statistical code passes tests".

### VF-59 · A cut-off model reply must not read as "nothing to do"
- **Trigger:** a batch or background LLM job that parses a structured reply and treats a missing or empty result as no work.
- **Symptom:** a truncated reply, parsed leniently, becomes a confident empty answer ("no suggestions") sent on to people. With models whose thinking counts against the output limit (for example Anthropic adaptive thinking and `max_tokens`), a limit sized for the output alone cuts the reply off.
- **Fix:** size the output limit for thinking plus output. After the call, fail the run unless the provider reports its normal completion reason (`end_turn` for Anthropic), and fail it if the reply doesn't match the expected schema. Never map a cut-off, a refusal or a parse failure to an empty result. Let the job fail visibly so alerting fires; retry cut-offs, but don't retry refusals blindly.
- **Verify:** a test feeds a cut-off reply, a refusal and invalid JSON. Each fails the run and sends nothing.
- **Source:** field report, December 2026.

### VF-60 · SDK timeouts multiply with your own retries
- **Trigger:** an LLM SDK client built with default settings at several call sites, inside a wrapper that also retries.
- **Symptom:** one stalled request holds a job for many minutes. SDK defaults can be a long per-request timeout plus their own retries, multiplied by the wrapper's retries, so health checks read it as a hang and a watchdog restarts the service.
- **Fix:** build every client in one factory with explicit connect and read timeouts, and turn SDK retries off when your wrapper retries. Use it at every construction site (chat, embeddings, vision), and grep for direct constructors in review.
- **Source:** field report, December 2026.
