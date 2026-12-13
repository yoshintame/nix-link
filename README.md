# nix-link

Link config files into the home directory as live symlinks to their checkouts, through [home-manager](https://github.com/nix-community/home-manager).

A config lives in a repository, and the path an application reads is a symlink into the working copy of that repository: an edit on either side is the same file, and no switch is needed to see it. Where the working copy is missing, the link falls back to a pinned copy in the Nix store, so the same configuration still activates on a machine without the clone.

## Roots

A root is a source of links: a live checkout on disk, a pinned store path, or both.

```nix
nixLink.roots = {
  dotfiles.live = "/Users/me/.dotfiles";
  karabiner-config.pinned = inputs.karabiner-config;
  agent-harness = {
    pinned = inputs.agent-harness;
    live = "/Users/me/Development/agent-harness";
  };
};
```

The live path of a root is its `live`, else `<liveBase>/<name>` when `nixLink.liveBase` is set, else none. A root links live, through `config.lib.file.mkOutOfStoreSymlink`, when its live path exists or when it has no `pinned`. Otherwise it links the `pinned` copy from the store, with an evaluation warning if a live path was configured. A root with neither, and a link to an undeclared root, fail evaluation.

The check of the live path reads the disk of the evaluating machine and needs `--impure`: in pure evaluation `builtins.pathExists` of a path outside the store is always false, so a root with `pinned` links the store copy.

## Links

```nix
nixLink.links = {
  "~/.config/ghostty" = "modules/home/ghostty/config";
  "~/.hammerspoon".root = "hammerspoon-config";
  "~/.config/karabiner/karabiner.json" = {
    root = "karabiner-config";
    path = "karabiner.json";
  };
  "~/.config/fish" = {
    path = "modules/home/fish/config/**";
    glob = true;
    exclude = [ "fish_variables" ];
  };
};
```

The id of a link is its destination: a leading `~/` and a trailing `/` are dropped, and the rest is the `home.file` target, relative to the home directory. A string is a `path` in `nixLink.defaultRoot`; an empty `path` links the root itself.

A plain link is one symlink to `path`, so files added under a linked directory appear at once. A glob link, a `path` ending in `**` with `glob = true`, makes the destination a real directory with a symlink for every file under the base, recursively. Directories named `node_modules` and `.git` are skipped, and `exclude` drops files by their path relative to the base. The file list is read at evaluation, so a new file under a glob links on the next activation. A glob base that is missing from an existing root fails evaluation; a root without its live checkout and without `pinned` gives no files.

`nixLink.defaults.link.force = true` sets `force` on every `home.file` entry the links produce, so activation replaces what is at the target.

## Usage

```nix
{
  inputs.nix-link.url = "github:yoshintame/nix-link";

  # in a home-manager configuration
  imports = [ inputs.nix-link.homeManagerModules.default ];
}
```

The module carries the key `nix-link`, so the module system loads it once even when it is imported from several copies of this flake, such as the inputs of two different flakes: the first copy wins and the others are ignored even at another revision, so keep one nix-link revision with `follows`. For the same reason a path in `disabledModules` does not match it; disable it with `disabledModules = [ { key = "nix-link"; } ]`.

```nix
{
  nixLink = {
    enable = true;
    liveBase = "/Users/me/Development";
    roots.dotfiles.live = "/Users/me/.dotfiles";
    roots.karabiner-config.pinned = inputs.karabiner-config;
    defaults.link.force = true;
    links."~/.config/karabiner/karabiner.json" = {
      root = "karabiner-config";
      path = "karabiner.json";
    };
  };
}
```

## Options

| Option | Meaning |
|---|---|
| `nixLink.enable` | produce `home.file` entries from `links` (default `false`) |
| `nixLink.roots.<name>.{pinned,live}` | store path and live checkout of a root |
| `nixLink.liveBase` | directory of live checkouts, `<liveBase>/<name>` for a root without `live` |
| `nixLink.defaultRoot` | root of a link without `root` (default `dotfiles`) |
| `nixLink.links.<dest>` | a path in the default root, or `{ root, path, glob, exclude }` |
| `nixLink.defaults` | `link.force` sets `force` on the entries; other keys are accepted and unused |
| `nixLink.clean` | accepted and unused |

## Development

```sh
just check   # nix flake check: formatting and home-manager module eval tests
just fmt
```
