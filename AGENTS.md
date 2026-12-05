# Development instructions

- Work in C:/GPT-Workspace/arkanoid using SE for local source changes.
- Repository: https://github.com/xcliming-svg/arkanoid
- Godot 4.7.2 Standard, GDScript, Compatibility, single-threaded Web export.
- Start fresh; do not port existing HTML/JS or old Godot implementation.
- Reference visual rules in docs/reference.md, not as gameplay requirements.
- Before changes: inspect files and git status; make an implementation and test plan.
- After changes: import, run relevant tests, run headless smoke test, export Web, inspect errors, correct and repeat. Report unrun checks separately.
- Keep .godot and generated builds out of Git; commit .gd.uid files created by Godot.
- Do not publish third-party assets until rights for public source distribution and game export are documented.
- Do not force push, rewrite remote history, or silently discard changes.
- Push validated changes to main; inspect GitHub Actions and Pages preview. Use separate branches for larger work when requested.
