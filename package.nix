{
  niceHaskell,
  saylandSrc,
  hs-bindgen,
  z3,
}:
niceHaskell.mkPackageNoIFD {
  src = ./.;
  cabal2nix = ./cabal.nix;
  enableSeparateBinOutput = true;
  # Liquid Haskell checks src/Image.hs while compiling and needs the z3 SMT solver.
  overrideCabal = old: {libraryToolDepends = (old.libraryToolDepends or []) ++ [z3];};
  dependencies = {
    sayland = niceHaskell.mkPackageNoIFD {
      src = saylandSrc;
      cabal2nix = "${saylandSrc}/cabal.nix";
    };
    hs-bindgen-runtime = niceHaskell.mkPackageNoIFD {
      src = "${hs-bindgen}/hs-bindgen-runtime";
      cabal2nix = "${hs-bindgen}/nix/generated/hs-bindgen-runtime.nix";
    };
  };
}
