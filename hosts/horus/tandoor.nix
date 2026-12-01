{config, ...}: let
  dataDir = "/var/lib/tandoor-recipes";
in {
  services.tandoor-recipes = {
    enable = true;
    port = 7453;
    extraConfig = {
      # See https://docs.tandoor.dev/install/manual/#nginx
      GUNICORN_MEDIA = true;
      MEDIA_ROOT = "${dataDir}/media";
      ALLOWED_HOSTS = "tandoor.${config.site.domain}";
    };
  };

  my.services.tandoor = {
    port = config.services.tandoor-recipes.port;
    # Tandoor mobile clients use app API authentication; proxy SSO and mTLS block them.
    access.ssoGate.enable = false;
    access.mTLS.enable = false;
    persistence."/persist/backup".directories = [
      {
        directory = dataDir;
        user = "tandoor_recipes";
        group = "tandoor_recipes";
      }
    ];
  };
}
