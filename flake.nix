{
  # The dev shell, with the cross compiler for the tablet: building a release
  # (.github/workflows/release.yml), or the app by hand (README)
  inputs.remarkable-sdk.url = "github:cyprienruffino/reNix-devtools";

  outputs = { remarkable-sdk, ... }: {
    devShells = remarkable-sdk.devShells;
  };
}
