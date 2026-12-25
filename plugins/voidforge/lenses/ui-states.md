# Lens: UI states (code-level; pair with /voidforge:ux for screenshots)

- Each changed component handles **loading, empty, error and success** states, and the error state shows the server's specific message (VF-40).
- **Render gates**: any `if (!prop) return null` or conditional render keyed on a prop, context value or flag the diff changed or removed. Is the component now invisible for some user state, signed in or signed out (VF-45)?
- Async state machines: never show success before confirmation; never show the old value beside an "updated" banner.
- Double submit: the button stays off until the next page is there and comes back only when the request failed, and the server refuses a second live record. Repro on a throttled line (about 2 s delay) with repeated presses, not only a fast double click.
- Values shown once (a new key or link): rendering only reads. A `useState` initializer that takes and deletes the value loses it when React discards a render and starts again, and a refresh after the action can wipe it. Press the real button dozens of times; one pass proves little.
- Summary lines ("all is well", "0 open"): every source of open trouble is counted, acknowledged items included until they are resolved.
- Loaders: every way out (error, timeout, leaving the view) frees what was loaded, ends in a state that is not retried every frame, and ignores late answers.
- Forms: validation messages, disabled and pending states, keyboard submit, focus moved to the first error.
- Accessibility: labels, keyboard reachability, focus management on dialogs, contrast (an opacity modifier halves effective contrast).
- Layout traps: an overlay beside an iframe needs a portal; percentage heights inside flex children collapse.
- Generated media routes (OG images) return image content (VF-44).
- Repro preference: the exact user state and steps, plus a screenshot path if the app runs.
