# Lens: claims versus code

Compare what the project *says* against what the code does.

- Each requirement, README feature, CHANGELOG line or "done" claim the diff touches maps to code on a live path, and ideally to a test. List every claim with no backing code.
- Stubs: `throw new Error('Implement…')`, `TODO` handlers returning `{ ok: true }`, adapters returning hardcoded success, and default branches in dispatchers returning fake success. Each is High.
- Numbers in docs and UI (counts, limits, prices, versions) are computed or match their source.
- Config the docs describe actually exists and is read (env var names, flags, endpoints).
- Repro preference: the claim quoted next to the grep that shows its absence.
