{
  config,
  pkgs,
  ...
}: let
  pythonPackages = pkgs.python3Packages;

  ytimport = pythonPackages.buildPythonPackage {
    pname = "beets-ytimport";
    version = "1.13.0";

    src = pkgs.fetchFromGitHub {
      owner = "mgoltzsche";
      repo = "beets-ytimport";
      rev = "v1.13.0";
      hash = "sha256-EwSL1rBEPTcMfrlTkQcqRuhR8OtibBZqA0qQz4+qLEw=";
    };

    format = "setuptools";

    build-system = [
      pythonPackages.setuptools
    ];

    # Beets is already provided by the parent package.
    pythonRemoveDeps = ["beets"];

    dependencies = with pythonPackages; [
      ytmusicapi
      yt-dlp
    ];

    doCheck = false;
  };

  beetsWithPlugins = pythonPackages.beets.override {
    pluginOverrides = {
      ytimport = {
        enable = true;
        propagatedBuildInputs = [ytimport];
      };
    };
  };
in {
  programs.beets = {
    enable = true;
    package = beetsWithPlugins;

    settings = {
      plugins = [
        "musicbrainz"
        "ytimport"
      ];

      musicbrainz = {
        search_limit = 5;
        data_source_mismatch_penalty = 0.5;
        search_query_ascii = false;
        genres = false;
        genres_tag = "genre";

        external_ids = {
          discogs = false;
          bandcamp = false;
          spotify = false;
          deezer = false;
          tidal = false;
        };

        extra_tags = [];
        aliases_as_credits = false;
      };

      ytimport = {
        directory = "${config.xdg.cacheHome}/beets/ytimport";
        import = true;
        reimport = false;
        format = "bestaudio/best";
        likes = false;
      };
    };
  };

  home.packages = [
    pkgs.ffmpeg
  ];
}
