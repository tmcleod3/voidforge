# Lens: UI states (code-level; pair with /voidforge:ux for screenshots)

- Each changed component handles **loading, empty, error and success** states, and the error state shows the server's specific message (VF-40).
- **Render gates**: any `if (!prop) return null` or conditional render keyed on a prop, context value or flag the diff changed or removed. Is the component now invisible for some user state, signed in or signed out (VF-45)?
- Async state machines: never show success before confirmation; never show the old value beside an "updated" banner.
- Double submit: one intent gives one completed operation. After a success the button stays off until the result is shown (the next page, or the emptied form), not just until the server answers. After an ambiguous network failure the retry carries the same idempotency key (VF-57). Repro on a throttled line (about 2 s delay) with repeated presses, not only a fast double click.
- Values shown once (a new key or link): rendering only reads. A `useState` initializer that takes and deletes the value loses it when React discards a render and starts again, and a refresh after the action can wipe it. Repro: make a sibling suspend once so that the first render is thrown away, and check that the value is still there; then press the real button dozens of times.
- Summary lines ("all is well", "0 open"): list every kind of record that can mean trouble and check that each is counted; acknowledged but unresolved items count.
- Loaders: every way out (error, timeout, leaving the view) releases what the loader itself holds, does not start the same failing request again on every frame, and ignores a late answer for a view already left. Repro: refuse one file, delay one, leave while loading.
- Forms: validation messages, disabled and pending states, keyboard submit, focus moved to the first error.
- Accessibility: labels, keyboard reachability, focus management on dialogs, contrast (an opacity modifier halves effective contrast).
- Layout traps: an overlay beside an iframe needs a portal; percentage heights inside flex children collapse.
- Generated media routes (OG images) return image content (VF-44).
- Repro preference: the exact user state and steps, plus a screenshot path if the app runs.
