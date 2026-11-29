{
  config,
  lib,
}: {
  domain,
  allowedGroups,
}: {
  services.oauth2-proxy.nginx.virtualHosts.${domain}.allowed_groups = allowedGroups;
  services.nginx.virtualHosts.${domain}.locations."@redirectToAuth2ProxyLogin".return =
    lib.mkForce "307 https://${config.services.oauth2-proxy.nginx.domain}/oauth2/start?rd=https://${domain}$request_uri";
}
