# SDK source comments

- Document every public SDK type and member. Describe what callers can rely on, including defaults, units, callback timing, or side effects when relevant.
- On internal types, explain who owns the state and how it changes when that knowledge matters to a maintainer. Preserve the reasoning behind queue order, persistence, retries, cancellation, and teardown in core classes.
- Put a shared contract on its protocol or interface. Keep platform-specific decisions beside the code they explain. Use the same terms on iOS and Android for behavior they share.
- Use a local comment for a decision someone might reasonably undo. For example, explain why a tooltip still guards against a second tap when Reduce Motion makes the transition instant.
- Leave straightforward private accessors, forwarding methods, and UI constants undocumented when their names convey everything. Keep even a short property's comment if it explains a constraint, such as an identifier being valid for only one capture.

For example, a callback that closes a connection may also run when the connection is already idle. Document that guarantee on the API a caller uses. In the implementation, explain the ordering only where an edit could cause the callback to run twice or before cleanup finishes.
