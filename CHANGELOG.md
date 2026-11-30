# Changelog

All changes to the VeeCode APIP fork of [callistaenterprise/kong-plugin-mtls-auth](https://github.com/callistaenterprise/kong-plugin-mtls-auth) and [callistaenterprise/kong-plugin-mtls-acl](https://github.com/callistaenterprise/kong-plugin-mtls-acl). Neither upstream has releases; this fork starts from upstream commits `7007140` (mtls-auth) and `c2ce6a1` (mtls-acl), both at version `1.0.0`. The rock's version follows mtls-auth.

## 1.0.0.3

### Changed

- Kong plugin names are now `apip-mtls-auth` and `apip-mtls-acl` (were `mtls-auth` and `mtls-acl`), so they never clash with upstream or Kong Enterprise plugins. Enable them with `KONG_PLUGINS=bundled,apip-mtls-auth,apip-mtls-acl`. The old names are no longer installed.

## 1.0.0.2

First release with `mtls-acl`, and the first as `apip-plugin-mtls`. For `mtls-acl`, lists every change on top of upstream.

### Security

- `mtls-acl`: a client with any certificate the CA signed could pass the ACL by sending the certificate header itself. Our earlier port ran `mtls-acl` (priority 1602) before `mtls-auth` (1601), so it read the header as the client sent it; a client that sent none was rejected even when allowed. `mtls-acl` now runs after `mtls-auth` (priority 950, as upstream) and takes the value from what `mtls-auth` read from the certificate, never from the request. That earlier port was never published as a rock.

### Changed

- `mtls-acl`: answers 403 when `mtls-auth` did not set `certificate_header_name` on the request: `mtls-auth` is not on the route, or its `upstream_cert_*_header` settings name other headers.
- `mtls-acl`: ported to the Kong 3.x plugin API, and the pre-3.x leftovers removed.
- `mtls-auth`: keeps the value of each header it sets in `kong.ctx.shared.mtls_auth_headers`, keyed by the lowercase header name, for `mtls-acl`.
- Rock and repo renamed from `apip-plugin-mtls-auth` to `apip-plugin-mtls`; the rock now installs both plugins. The Kong plugin names stay `mtls-auth` and `mtls-acl`.

### Added

- `mtls-acl` moved into this repo, with its history, from `veecode-platform/kong-plugin-mtls-acl`.
- Specs for the `mtls-acl` schema, and for both plugins on one route, including client-sent certificate headers.

## 1.0.0.1

First APIP release. Lists every change on top of upstream.

### Fixed

- A request with a valid certificate that lacks a configured field (for example no `O` while `upstream_cert_org_header` is set) failed with a 500. The header is now removed instead, so the upstream never sees a value the client sent.

### Changed

- Ported to the Kong 3.x plugin API: upstream extends `kong.plugins.base_plugin`, removed in Kong 3.0, and does not load on Kong 3.x.
- Priority raised from 975 to 1601: after `cors` (2000) and `session` (1900), before every bundled auth plugin (`jwt` 1450 and lower). Plugins that read the headers this plugin sets, such as `mtls-acl`, need a lower priority.
- Rock renamed from `kong-plugin-mtls-auth` to `apip-plugin-mtls-auth`; the Kong plugin name stays `mtls-auth`.
- Removed the commented-out pre-3.x code.

### Added

- Schema and integration specs, run against `veecode/kong` on the `postgres` and `off` strategies.
- README section on the nginx settings for client-certificate verification.
