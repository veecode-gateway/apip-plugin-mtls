# Changelog

All changes to the VeeCode APIP fork of [callistaenterprise/kong-plugin-mtls-auth](https://github.com/callistaenterprise/kong-plugin-mtls-auth). Upstream has no releases; this fork starts from upstream commit `7007140` at version `1.0.0`.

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
