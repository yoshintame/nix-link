{ inputs, lib, ... }:
let
  report =
    area: failed:
    throw "nix-link ${area} tests failed:\n${
      lib.concatMapStringsSep "\n" (
        c:
        "- ${c.name}\n    expected: ${builtins.toJSON c.expected}\n    actual:   ${builtins.toJSON c.result}"
      ) failed
    }";
  suite =
    pkgs: area: failed:
    if failed == [ ] then
      pkgs.runCommandLocal "nix-link-${area}-tests" { } "touch $out"
    else
      report area failed;
in
{
  perSystem =
    { pkgs, ... }:
    {
      checks.home-manager = suite pkgs "home-manager" (
        import ../tests/home-manager.nix {
          inherit lib inputs;
          homeManagerModule = ../modules/home-manager.nix;
        }
      );
    };
}
