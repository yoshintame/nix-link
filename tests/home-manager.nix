{
  lib,
  inputs,
  homeManagerModule,
}:
let
  home = "/home/u";
  checkout = ./fixtures/checkout;
  live = toString checkout;
  pinned = "${checkout}";
  absent = "/nonexistent/nix-link";

  eval =
    modules:
    let
      pkgs = inputs.nixpkgs.legacyPackages.x86_64-linux;
      hmLib = import "${inputs.home-manager}/modules/lib/stdlib-extended.nix" pkgs.lib;
    in
    (hmLib.evalModules {
      class = "homeManager";
      specialArgs.modulesPath = "${inputs.home-manager}/modules";
      modules =
        import "${inputs.home-manager}/modules/modules.nix" {
          inherit pkgs;
          lib = hmLib;
        }
        ++ [
          homeManagerModule
          {
            home = {
              username = "u";
              homeDirectory = home;
              stateVersion = "25.05";
            };
            nixLink.enable = lib.mkDefault true;
          }
        ]
        ++ modules;
    }).config;

  linkOf =
    file:
    if lib.isDerivation file.source then
      { live = lib.head (builtins.match "ln -s '?([^']*)'? [$]out" file.source.buildCommand); }
    else
      { pinned = toString file.source; };

  linksOf =
    modules:
    lib.mapAttrs (_: linkOf) (
      lib.filterAttrs (name: _: lib.hasPrefix "t/" name) (eval modules).home.file
    );

  throws = modules: !(builtins.tryEval (builtins.deepSeq (linksOf modules) null)).success;

  glob = {
    root = "comp";
    path = "tree/**";
    glob = true;
    exclude = [ "skip.conf" ];
  };
in
lib.debug.runTests {
  testPlainLinkFromDefaultRoot = {
    expr = linksOf [
      {
        nixLink.roots.dotfiles.live = live;
        nixLink.links."~/t/app" = "app";
      }
    ];
    expected."t/app".live = "${live}/app";
  };

  testDestinationTrailingSlash = {
    expr = linksOf [
      {
        nixLink.roots.dotfiles.live = live;
        nixLink.links."~/t/app/" = "app/config.toml";
      }
    ];
    expected."t/app".live = "${live}/app/config.toml";
  };

  testLiveWithoutPinnedLinksEvenIfAbsent = {
    expr = linksOf [
      {
        nixLink.roots.dotfiles.live = absent;
        nixLink.links."~/t/app" = "app";
      }
    ];
    expected."t/app".live = "${absent}/app";
  };

  testDefaultRootOption = {
    expr = linksOf [
      {
        nixLink.defaultRoot = "comp";
        nixLink.roots.comp.live = live;
        nixLink.links."~/t/app" = "app";
      }
    ];
    expected."t/app".live = "${live}/app";
  };

  testWholeRootLink = {
    expr = linksOf [
      {
        nixLink.roots.comp.live = live;
        nixLink.links."~/t/comp".root = "comp";
      }
    ];
    expected."t/comp".live = live;
  };

  testLiveCheckoutPreferredOverPinned = {
    expr = linksOf [
      {
        nixLink.roots.comp = {
          inherit live;
          pinned = checkout;
        };
        nixLink.links."~/t/app" = {
          root = "comp";
          path = "app";
        };
      }
    ];
    expected."t/app".live = "${live}/app";
  };

  testPinnedFallbackWhenCheckoutAbsent = {
    expr = linksOf [
      {
        nixLink.roots.comp = {
          live = absent;
          pinned = checkout;
        };
        nixLink.links."~/t/app" = {
          root = "comp";
          path = "app";
        };
      }
    ];
    expected."t/app".pinned = "${pinned}/app";
  };

  testPinnedOnly = {
    expr = linksOf [
      {
        nixLink.roots.comp.pinned = checkout;
        nixLink.links."~/t/app" = {
          root = "comp";
          path = "app";
        };
      }
    ];
    expected."t/app".pinned = "${pinned}/app";
  };

  testLiveBase = {
    expr =
      map
        (
          liveBase:
          linksOf [
            {
              nixLink.liveBase = liveBase;
              nixLink.roots.checkout.pinned = checkout;
              nixLink.links."~/t/app" = {
                root = "checkout";
                path = "app";
              };
            }
          ]
        )
        [
          (toString ./fixtures)
          absent
        ];
    expected = [
      { "t/app".live = "${live}/app"; }
      { "t/app".pinned = "${pinned}/app"; }
    ];
  };

  testRootLiveOverridesLiveBase = {
    expr = linksOf [
      {
        nixLink.liveBase = absent;
        nixLink.roots.comp = {
          inherit live;
          pinned = checkout;
        };
        nixLink.links."~/t/app" = {
          root = "comp";
          path = "app";
        };
      }
    ];
    expected."t/app".live = "${live}/app";
  };

  testGlobLinksEachFileOfLiveCheckout = {
    expr = linksOf [
      {
        nixLink.roots.comp.live = live;
        nixLink.links."~/t/tree" = glob;
      }
    ];
    expected = {
      "t/tree/a.conf".live = "${live}/tree/a.conf";
      "t/tree/sub/b.conf".live = "${live}/tree/sub/b.conf";
    };
  };

  testGlobFallsBackToPinned = {
    expr = linksOf [
      {
        nixLink.roots.comp = {
          live = absent;
          pinned = checkout;
        };
        nixLink.links."~/t/tree" = glob;
      }
    ];
    expected = {
      "t/tree/a.conf".pinned = "${pinned}/tree/a.conf";
      "t/tree/sub/b.conf".pinned = "${pinned}/tree/sub/b.conf";
    };
  };

  testGlobOverAbsentCheckoutWithoutPinnedIsEmpty = {
    expr = linksOf [
      {
        nixLink.roots.comp.live = absent;
        nixLink.links."~/t/tree" = glob;
      }
    ];
    expected = { };
  };

  testForceFromDefaults = {
    expr =
      map
        (
          defaults:
          lib.mapAttrs (_: f: f.force) (
            lib.filterAttrs (name: _: lib.hasPrefix "t/" name)
              (eval [
                {
                  nixLink = {
                    inherit defaults;
                    roots.comp = {
                      inherit live;
                      pinned = checkout;
                    };
                    links."~/t/live" = {
                      root = "comp";
                      path = "app";
                    };
                    links."~/t/tree" = glob;
                  };
                }
              ]).home.file
          )
        )
        [
          { link.force = true; }
          { }
        ];
    expected = [
      {
        "t/live" = true;
        "t/tree/a.conf" = true;
        "t/tree/sub/b.conf" = true;
      }
      {
        "t/live" = false;
        "t/tree/a.conf" = false;
        "t/tree/sub/b.conf" = false;
      }
    ];
  };

  testImportFromAnotherStorePathIsDeduplicated = {
    expr = linksOf [
      (builtins.path {
        path = homeManagerModule;
        name = "nix-link-copy.nix";
      })
      {
        nixLink.roots.dotfiles.live = live;
        nixLink.links."~/t/app" = "app";
      }
    ];
    expected."t/app".live = "${live}/app";
  };

  testDisabledLinksNothing = {
    expr = linksOf [
      {
        nixLink.enable = false;
        nixLink.roots.dotfiles.live = live;
        nixLink.links."~/t/app" = "app";
      }
    ];
    expected = { };
  };

  testThrows = {
    expr = map throws [
      [ { nixLink.links."~/t/app" = "app"; } ]
      [
        {
          nixLink.roots.dotfiles.live = live;
          nixLink.links."~/t/app" = {
            root = "missing";
            path = "app";
          };
        }
      ]
      [
        {
          nixLink.roots.comp = { };
          nixLink.links."~/t/app" = {
            root = "comp";
            path = "app";
          };
        }
      ]
      [
        {
          nixLink.roots.comp.live = live;
          nixLink.links."~/t/tree" = glob // {
            path = "missing/**";
          };
        }
      ]
    ];
    expected = [
      true
      true
      true
      true
    ];
  };
}
