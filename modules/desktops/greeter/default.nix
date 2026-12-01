{ buildGoModule }:
buildGoModule {
  pname = "desktop-greeter";
  version = "1.0";
  src = ./.;
  vendorHash = null; # standard library only
  env.CGO_ENABLED = 0;
  meta.mainProgram = "desktop-greeter";
}
