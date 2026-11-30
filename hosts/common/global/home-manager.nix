{
  inputs,
  outputs,
  domainModule,
  ...
}: {
  imports = [inputs.home-manager.nixosModules.home-manager];
  home-manager = {
    useUserPackages = true;
    useGlobalPkgs = true;
    extraSpecialArgs = {
      inherit inputs outputs domainModule;
    };
  };

  environment.pathsToLink = ["/share/xdg-desktop-portal" "/share/applications"];
}
