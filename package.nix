# locale-settings: an AppLoad app for the tablet's locale, its time
# zone and keyboard layout (locale-settings.sh).
#
# For reNix (https://github.com/cyprienruffino/reNix), which calls it with
# callPackage: mkAppLoadApp is reNix's builder of AppLoad apps, and src this
# repo. The result is the app's folder. reNix's remarkable.localeSettings
# installs it.
{ lib, mkAppLoadApp, src, fetchFromGitHub, bash, coreutils, gnused, gnugrep, gawk, ... }:

let
  # appload.h, AppLoad's backend protocol
  xochitl-helpers = fetchFromGitHub {
    owner = "cyprienruffino";
    repo = "xochitl-helpers";
    rev = "66f0e1b39391c38788ea183a4c4359db2cc2ca84";
    hash = "sha256-SuO6PZZWUS+SDCvh/PdsCc7ZJQjPPEJrxzSxwsvda58=";
  };
in
mkAppLoadApp {
  pname = "locale-settings";
  version = "0.1.0";
  inherit src;

  cmakeFlags = [
    "-DXOCHITL_HELPERS=${xochitl-helpers}"
    "-DSCRIPT_SHELL=${bash}/bin/bash"
    "-DRUNTIME_PATH=${lib.makeBinPath [ coreutils gnused gnugrep gawk ]}"
  ];
}
