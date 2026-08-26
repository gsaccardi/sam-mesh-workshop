# Contributing

Contributions should make the workshop safer, clearer, or more repeatable without making the participant path larger.

## Development loop

```bash
make check
./workshop demo offline
```

If terminal copy or timing changes, regenerate the committed README animation on macOS with `make preview` and review the resulting GIF before committing it.

Live public-mesh tests are deliberately not part of CI: they require identity enrollment and depend on external peers. If a change touches live commands, test it manually on macOS and describe the result in the pull request without attaching credentials or identity state.

## Pull requests

- Keep Bash compatible with macOS Bash 3.2 unless the prerequisite is intentionally changed.
- Use `scripts/lib.sh` for reusable state, process, and output helpers.
- Preserve a visibly labeled offline path for every presenter-critical live path.
- Add dependency-free regression tests for parsing and command behavior.
- Update the upstream review date when SAM command syntax or policy semantics are revalidated.
- Never commit `.workshop/`, tokens, identity databases, peer-specific recordings, or participant data.

Security-sensitive reports belong in a private advisory, as described in [SECURITY.md](SECURITY.md).
