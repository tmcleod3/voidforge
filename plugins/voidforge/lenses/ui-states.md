# Lens: UI states (code-level; pair with /voidforge:ux for screenshots)

- Each changed component handles **loading, empty, error and success** states, and the error state shows the server's specific message (VF-40).
- **Render gates**: any `if (!prop) return null` or conditional render keyed on a prop, context value or flag the diff changed or removed. Is the component now invisible for some user state, signed in or signed out (VF-45)?
- Async state machines: never show success before confirmation; never show the old value beside an "updated" banner; double-submit protection.
- Forms: validation messages, disabled and pending states, keyboard submit, focus moved to the first error.
- Accessibility: labels, keyboard reachability, focus management on dialogs, contrast (an opacity modifier halves effective contrast).
- Layout traps: an overlay beside an iframe needs a portal; percentage heights inside flex children collapse.
- Generated media routes (OG images) return image content (VF-44).
- Repro preference: the exact user state and steps, plus a screenshot path if the app runs.
