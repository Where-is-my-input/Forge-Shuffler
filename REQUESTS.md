# Requests

The owner's requests, sent from WIMI-Dashboard, waiting to become roadmap items.
A Claude session here takes each one in when it starts work and before each next
roadmap item, as the `roadmap` skill says (a new item, or added to one already
there), then deletes it from this file in the same commit as the roadmap change.
Don't edit this file while it has changes not committed: the dashboard may be
writing it.

- **Sent 11 December 2026:** Use wimi-components wherever it already does the job, so nothing gets built twice. Compare this project's own code with the library: in `J:\GitHub Repositories\wimi-components` run `bash tools/wimi.sh list` and `bash tools/wimi.sh status "../Forge-Shuffler"`.
  - Each system the game wrote itself that a module already does (the test runner, input and rebinding, controller menus, settings, saves, scene loading, synth audio, Steam and ENet sessions, the debug overlay, and the rest) moves onto the module, as long as the game plays the same.
  - Installed modules that differ from the library are brought up to date; harvest any change made here first.
  - A module that almost fits is improved in the library, not copied here. What only this game needs stays here.
  Split it into items by system if it's big, and say what moved, what stayed and why.
