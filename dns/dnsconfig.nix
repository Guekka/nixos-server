{
  lib,
  hostConfig,
}: let
  domain = hostConfig.site.domain;
  host = hostConfig.networking.hostName;
  target = "${host}.${domain}.";
  serviceHostnames = lib.sort builtins.lessThan (
    lib.mapAttrsToList (_name: service:
      lib.toLower (
        if service.hostname != null
        then service.hostname
        else "${service.subdomain}.${domain}"
      ))
    hostConfig.my.services
  );
  invalidHostnames =
    lib.filter (
      hostname: hostname == domain || !(lib.hasSuffix ".${domain}" hostname)
    )
    serviceHostnames;
  uniqueHostnames = lib.unique serviceHostnames;
  duplicateHostnames =
    lib.filter (
      hostname: builtins.length (lib.filter (candidate: candidate == hostname) serviceHostnames) > 1
    )
    uniqueHostnames;
  recordLabel = hostname: lib.removeSuffix ".${domain}" hostname;
  records =
    lib.concatMapStringsSep "\n" (
      hostname: "  CNAME(${builtins.toJSON (recordLabel hostname)}, ${builtins.toJSON target}, TTL(300), CF_PROXY_OFF),"
    )
    serviceHostnames;
in
  assert invalidHostnames == [] || throw "DNSControl: service hostnames must be subdomains of ${domain}, got ${builtins.toJSON invalidHostnames}";
  assert duplicateHostnames == [] || throw "DNSControl: duplicate Horus service hostnames: ${builtins.toJSON duplicateHostnames}"; ''
    // Generated from Horus my.services. NO_PURGE protects the rest of the zone.
    D(${builtins.toJSON domain}, REGISTRAR(), SERVICE("cloudflare"), NO_PURGE,
    ${records}
    );
  ''
