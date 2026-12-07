{
  mkDerivation,
  base,
  containers,
  criterion,
  fcft,
  hs-bindgen-runtime,
  JuicyPixels,
  lib,
  liquidhaskell,
  pixman,
  relude,
  sayland,
  time,
  typed-process,
  unix,
  vector,
}:
mkDerivation {
  pname = "saybar";
  version = "0.0.0";
  src = ./.;
  isLibrary = false;
  isExecutable = true;
  libraryHaskellDepends = [
    base
    containers
    hs-bindgen-runtime
    liquidhaskell
    relude
    sayland
    time
    typed-process
    vector
  ];
  libraryPkgconfigDepends = [fcft pixman];
  executableHaskellDepends = [base containers relude sayland unix];
  executablePkgconfigDepends = [fcft];
  benchmarkHaskellDepends = [base criterion JuicyPixels relude];
  doHaddock = false;
  homepage = "https://github.com/saygo-png/saybar";
  description = "extensible Wayland bar configured in source";
  license = lib.meta.getLicenseFromSpdxId "GPL-3.0-or-later";
  mainProgram = "saybar";
}
