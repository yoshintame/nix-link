# nix-link

Library flake: a home-manager module that links config files as live symlinks into their checkouts, with a pinned store copy as fallback. Consumer: dotfiles (home-manager module).

- `modules/home-manager.nix` is the whole module: root resolution (live checkout, `liveBase`, pinned fallback), plain and glob links, and the `home.file` entries they produce.
- Every behavior change comes with a case in `tests/home-manager.nix`, with its files under `tests/fixtures/`; `just check` must be green before a commit.
- Releases are lightweight tags `vX.Y.Z`; consumers pin them through their flake.lock.
