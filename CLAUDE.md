<!-- wimi-dashboard:rules {"stopped":true,"pace":"until-done","codex":"small"} -->
## Project rules

Set by the owner on this project's Rules tab in the WIMI Dashboard, which
rewrites this block: change them there. Where they differ from the shared
rules in `~/.claude/CLAUDE.md` or a skill (the `roadmap` skill's one task at a
time, for one), these win.

- **Stopped:** the owner stopped working on this project from the WIMI
  Dashboard and doesn't mean to finish it. Don't work its roadmap: take no
  next item, don't take in `REQUESTS.md`, and start no agent, Codex task, loop
  round or scheduled run for it, whatever the other rules here or the default
  rules say about working the queue. A task already under way is finished
  (tests, commit, push), then stop and report. Only the owner's own message in
  chat starts work here; if it says to continue or to work the roadmap, say
  the project is stopped and ask before taking an item. Working on it again,
  from the dashboard, takes this line out.
- **Working the roadmap:** when told to work the roadmap, keep going until the
  queue is empty. After each item is finished, committed and reported, take
  the next one without waiting to be asked. Stop early only when everything
  left is waiting on the owner's answers, or when the owner says stop.
- **Codex:** the small tasks: S items, and M items kept to one or two systems.
  Hand them over and check them with the `codex-handoff` skill.
<!-- /wimi-dashboard:rules -->
