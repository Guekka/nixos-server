{
  config,
  lib,
  pkgs,
  ...
}: let
  port = 14935;
  smtp = config.services.smtp;
  smtpConfigUpdate = pkgs.writeText "kavita-smtp-config.py" ''
    import os
    import sqlite3
    import sys

    data_dir, username_path, password_path, from_path, host, port, ssl_enabled = sys.argv[1:]
    db_path = os.path.join(data_dir, "config", "kavita.db")

    def read_secret(path):
        with open(path, encoding="utf-8") as secret_file:
            return secret_file.read().rstrip("\r\n")

    username = read_secret(username_path)
    password = read_secret(password_path)
    sender = read_secret(from_path)
    if not username or not password or not sender:
        raise SystemExit("Kavita SMTP requires non-empty shared SMTP secrets")
    if not os.path.exists(db_path):
        raise SystemExit("Kavita database is missing; refusing SMTP setup")

    connection = sqlite3.connect(db_path)
    try:
        columns = {row[1] for row in connection.execute("PRAGMA table_info(ServerSetting)")}
        if not columns:
            raise SystemExit("Kavita server settings table is missing; refusing SMTP setup")
        key_column = next((name for name in ("Key", "Kind") if name in columns), None)
        if key_column is None or "Value" not in columns:
            raise SystemExit("Kavita server settings schema is unsupported; refusing SMTP setup")

        values = {
            28: sender,
            30: username,
            31: password,
            32: host,
            33: port,
            34: "True" if ssl_enabled.lower() == "true" else "False",
        }
        for key, value in values.items():
            assignments = '"Value" = ?'
            if "RowVersion" in columns:
                assignments += ', "RowVersion" = "RowVersion" + 1'
            result = connection.execute(
                'UPDATE "ServerSetting" SET ' + assignments + ' WHERE "' + key_column + '" = ?',
                (value, key),
            )
            if result.rowcount == 0:
                insert_columns = ['"' + key_column + '"', '"Value"']
                insert_values = [key, value]
                if "RowVersion" in columns:
                    insert_columns.append('"RowVersion"')
                    insert_values.append(0)
                placeholders = ", ".join("?" for _ in insert_values)
                connection.execute(
                    'INSERT INTO "ServerSetting" (' + ", ".join(insert_columns) + ') VALUES (' + placeholders + ')',
                    insert_values,
                )
        connection.commit()
    finally:
        connection.close()
  '';
in {
  services.kavita = {
    enable = true;
    credentials.token_key = config.sops.secrets.kavita-token-key.path;
    settings = {
      Port = port;
      TokenKey = "@token_key@";
    };
  };

  sops.secrets.kavita-token-key.sopsFile = ../secrets.yaml;

  systemd.services.kavita = {
    after = ["sops-install-secrets.service"];
    requires = ["sops-install-secrets.service"];
    serviceConfig.SupplementaryGroups = [smtp.group];
    preStart = lib.mkAfter ''
      ${pkgs.python3}/bin/python3 ${smtpConfigUpdate} \
        ${lib.escapeShellArg config.services.kavita.dataDir} \
        ${lib.escapeShellArg smtp.usernameFile} \
        ${lib.escapeShellArg smtp.passwordFile} \
        ${lib.escapeShellArg smtp.fromAddressFile} \
        ${lib.escapeShellArg smtp.host} \
        ${toString smtp.port} \
        ${lib.boolToString (smtp.secure || smtp.startTls)}
    '';
  };

  sops.secrets.smtp-username.restartUnits = ["kavita.service"];
  sops.secrets.smtp-password.restartUnits = ["kavita.service"];
  sops.secrets.smtp-from.restartUnits = ["kavita.service"];

  my.services.kavita = {
    inherit port;
    persistence."/persist/backup".directories = [
      {
        directory = config.services.kavita.dataDir;
        mode = "0750";
        user = "kavita";
        group = "kavita";
      }
    ];
  };
}
