---
name: terminal-previews
description: Show terminal output in a live Rex pane when the user is reviewing how it looks
---

# Terminal previews in Rex

If `$REX_BLOCK` is set and the user is reviewing how terminal output looks (a table, panel, layout, colors, truncation at a width, before/after of a CLI change), render it in a pane beside theirs. Chat text and question previews drop color and real widths, which are what the user is judging.

1. Write the preview as a script in the scratchpad, using the project's real rendering code or library.
2. Open it: `rex split -b "$REX_BLOCK" --focus=false -- bash -c "<command>; exec bash"`. Keep the printed block ID.
3. Check it renders: `rex capture -b <block-id>`.
4. Close superseded panes before opening a new one: `rex block close <block-id>`.

Ordinary command results, test output, and logs stay in chat.
