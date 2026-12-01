{
  config,
  lib,
  pkgs,
  ...
}: {
  services.kanidm.provision.systems.oauth2.immich = {
    displayName = "Immich";
    originLanding = "https://immich.${config.site.domain}";
    originUrl = [
      "https://immich.${config.site.domain}/auth/login"
      "https://immich.${config.site.domain}/user-settings"
      "app.immich:///oauth-callback"
    ];
    basicSecretFile = config.sops.secrets.immich-oauth-client-secret.path;
    scopeMaps = {
      immich_users = ["email" "openid" "profile"];
      web_app_users = ["email" "openid" "profile"];
    };
  };

  sops.secrets.immich-oauth-client-secret = {
    key = "immich-oauth-client-secret";
    sopsFile = ../../pluto/secrets.yaml;
    format = "yaml";
    owner = "root";
    group = "oidc-clients";
    mode = "0440";
  };

  users.users.immich.extraGroups = ["oidc-clients"];

  my.services.immich = {
    upstream = "http://${config.services.immich.host}:${toString config.services.immich.port}";
    proxyWebsockets = true;
    # Mobile flows use native OAuth; proxy SSO and mTLS would block the clients.
    access.ssoGate.enable = false;
    access.mTLS.enable = false;
    nginx.extraConfig = ''
      ## Per https://immich.app/docs/administration/reverse-proxy...
      client_max_body_size 50000M;
    '';
  };

  services.immich = {
    enable = true;
    package = pkgs.unstable.immich;
    settings = {
      backup.database = {
        enabled = true;
        cronExpression = "0 02 * * *";
        keepLastAmount = 14;
      };

      ffmpeg = {
        crf = 30;
        threads = 0;
        preset = "faster";
        targetVideoCodec = "vp9";
        acceptedVideoCodecs = [
          "vp9"
          "h264"
          "hevc"
        ];
        targetAudioCodec = "opus";
        acceptedAudioCodecs = [
          "aac"
          "mp3"
          "opus"
        ];
        acceptedContainers = [
          "webm"
          "ogg"
          "mov"
        ];
        targetResolution = "1440";
        maxBitrate = "0";
        bframes = -1;
        refs = 0;
        gopSize = 0;
        temporalAQ = false;
        cqMode = "auto";
        twoPass = false;
        preferredHwDevice = "auto";
        transcode = "optimal";
        accel = "disabled";
        accelDecode = true;
        tonemap = "hable";
        realtime = {
          enabled = false;
          videoCodecs = [
            "h264"
            "hevc"
          ];
          resolutions = [
            480
            720
            1080
          ];
        };
      };

      integrityChecks = {
        missingFiles = {
          enabled = true;
          cronExpression = "30 02 * * *";
        };
        untrackedFiles = {
          enabled = true;
          cronExpression = "0 03 * * *";
        };
        checksumFiles = {
          enabled = true;
          cronExpression = "0 05 * * *";
          timeLimit = 3600000;
          percentageLimit = 1;
        };
      };

      job = {
        thumbnailGeneration.concurrency = 3;
        metadataExtraction.concurrency = 5;
        videoConversion.concurrency = 1;
        faceDetection.concurrency = 2;
        smartSearch.concurrency = 2;
        backgroundTask.concurrency = 5;
        migration.concurrency = 5;
        search.concurrency = 5;
        sidecar.concurrency = 5;
        library.concurrency = 5;
        notifications.concurrency = 5;
        ocr.concurrency = 1;
        workflow.concurrency = 5;
        editor.concurrency = 2;
        integrityCheck.concurrency = 1;
      };

      logging = {
        enabled = true;
        level = "verbose";
      };

      machineLearning = {
        enabled = true;
        urls = ["http://localhost:3003"];
        availabilityChecks = {
          enabled = true;
          timeout = 2000;
          interval = 30000;
        };
        clip = {
          enabled = true;
          modelName = "immich-app/ViT-B-16-SigLIP-i18n-256__webli";
        };
        duplicateDetection = {
          enabled = true;
          maxDistance = 0.01;
        };
        facialRecognition = {
          enabled = true;
          modelName = "buffalo_l";
          minScore = 0.5;
          maxDistance = 0.4;
          minFaces = 3;
        };
        ocr = {
          enabled = true;
          modelName = "PP-OCRv5_mobile";
          maxResolution = 736;
          minDetectionScore = 0.5;
          minRecognitionScore = 0.8;
        };
      };

      map = {
        enabled = true;
        lightStyle = "https://tiles.immich.cloud/v1/style/light.json";
        darkStyle = "https://tiles.immich.cloud/v1/style/dark.json";
      };

      reverseGeocoding.enabled = true;
      metadata.faces."import" = true;

      passwordLogin.enabled = true;

      oauth = {
        enabled = true;
        issuerUrl = "https://auth.${config.site.domain}/oauth2/openid/immich";
        clientId = "immich";
        clientSecret._secret = config.sops.secrets.immich-oauth-client-secret.path;
        scope = "openid email profile";
        signingAlgorithm = "RS256";
        buttonText = "Sign in with Kanidm";
        autoRegister = true;
        autoLaunch = false;
      };

      storageTemplate = {
        enabled = true;
        hashVerificationEnabled = true;
        template = "{{y}}/{{y}}-{{MM}}/{{album}}/{{filename}}";
      };

      image = {
        thumbnail = {
          format = "webp";
          quality = 80;
          size = 250;
          progressive = false;
        };
        preview = {
          format = "webp";
          quality = 85;
          size = 1440;
          progressive = false;
        };
        fullsize = {
          enabled = false;
          format = "jpeg";
          quality = 80;
          progressive = false;
        };
        colorspace = "p3";
        extractEmbedded = false;
      };

      newVersionCheck = {
        enabled = false;
        channel = "stable";
      };

      nightlyTasks = {
        startTime = "04:00";
        databaseCleanup = true;
        missingThumbnails = true;
        clusterNewFaces = true;
        generateMemories = true;
        syncQuotaUsage = true;
      };

      trash = {
        enabled = true;
        days = 30;
      };

      theme.customCss = "";

      library = {
        scan = {
          enabled = true;
          cronExpression = "0 1 * * *";
        };
        watch.enabled = false;
      };

      templates.email = {
        welcomeTemplate = "";
        albumInviteTemplate = "";
        albumUpdateTemplate = "";
      };

      server = {
        externalDomain = "https://immich.${config.site.domain}";
        loginPageMessage = "";
        publicUsers = true;
      };

      user.deleteDelay = 7;
    };
    settings.notifications.smtp = {
      enabled = true;
      from = "Immich <immich@${config.site.domain}>";
      replyTo = "immich@${config.site.domain}";
      transport = {
        inherit (config.services.smtp) host port secure ignoreCert username;
        password._secret = config.services.smtp.passwordFile;
      };
    };
    environment = {
      # Never unload models, it uses less than 1GB of RAM and is much more pleasant to use when searching
      MACHINE_LEARNING_MODEL_TTL = "0";
      MACHINE_LEARNING_MODEL_TTL_POLL_S = "0";

      MACHINE_LEARNING_MODEL_REVISION = "v2";
    };
  };

  # reduce hardening to allow hardware acceleration
  systemd.services.immich-server.serviceConfig = {
    PrivateDevices = lib.mkForce false;
    DeviceAllow = "/dev/dri/renderD128 rwm";
    SupplementaryGroups = [config.services.smtp.group];
  };

  my.services.immich.persistence."/persist/backup".directories = [
    {
      directory = config.services.immich.mediaLocation;
      user = "immich";
      group = "immich";
      mode = "0750";
    }
  ];

  # TODO
  /*
  services.borgmatic.configurations.default.exclude_patterns = [
    # The immich database is dumped, no need to backup the live data
    "/persist/backup/${immichAppdataRoot}"
    # Expensive to compute, but can be regenerated
    "/persist/backup/${immichPhotosWithoutLibrary}"
  ];
  */
}
