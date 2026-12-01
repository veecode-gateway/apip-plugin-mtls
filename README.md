# apip-plugin-mtls

Two Kong Gateway plugins for mTLS clients, in one rock:

- `apip-mtls-auth` authenticates clients by their TLS client certificate and forwards certificate details to the upstream as headers. Kong OSS has no equivalent; the [mTLS plugin](https://docs.konghq.com/hub/kong-inc/mtls-auth/) is Enterprise-only.
- `apip-mtls-acl` allows or denies requests by one of those certificate details, typically the CN. It only works on a route or service that also has `apip-mtls-auth`.

This is the [VeeCode APIP](https://github.com/veecode-gateway) fork of [callistaenterprise/kong-plugin-mtls-auth](https://github.com/callistaenterprise/kong-plugin-mtls-auth) and [callistaenterprise/kong-plugin-mtls-acl](https://github.com/callistaenterprise/kong-plugin-mtls-acl), ported to the Kong 3.x plugin API. The Kong plugin names are `apip-mtls-auth` and `apip-mtls-acl` (upstream: `mtls-auth` and `mtls-acl`); the rock is `apip-plugin-mtls`. Changes from upstream are in [CHANGELOG.md](CHANGELOG.md).

## Installation

The plugins ship in VeeCode APIP images through the `apip-plugins` bundle. To install them on another Kong 3.x:

```bash
luarocks install apip-plugin-mtls
export KONG_PLUGINS=bundled,apip-mtls-auth,apip-mtls-acl
```

## Kong settings

`apip-mtls-auth` does not verify certificates itself: nginx does, and the plugin reads the result. Give nginx the CA that signs your client certificates, in `kong.conf` or as environment variables:

```pre
nginx_proxy_ssl_client_certificate = /path/to/client-ca.crt
nginx_proxy_ssl_verify_client = optional
```

`nginx_proxy_ssl_verify_client` applies to the whole proxy listener, not one route:

| Value | Request without a certificate | Request with a certificate the CA did not sign |
| --- | --- | --- |
| `optional` (recommended) | Reaches Kong; routes with `apip-mtls-auth` answer `error_response_code` (401), other routes serve it | Rejected by nginx with 400 |
| `on` | Rejected by nginx with 400 on every route | Rejected by nginx with 400 |

Without these settings, every request to a route with `apip-mtls-auth` gets `error_response_code`. For certificates signed by an intermediate CA, put the whole chain in the CA file and raise `nginx_proxy_ssl_verify_depth` (default 1).

## apip-mtls-auth

To enable the plugin on one service:

```bash
curl -X POST http://localhost:8001/services/{ID}/plugins \
    --data "name=apip-mtls-auth" \
    --data "config.upstream_cert_cn_header=X-Client-CN"
```

In declarative config:

```yaml
plugins:
- name: apip-mtls-auth
  config:
    upstream_cert_cn_header: X-Client-CN
```

Every configured header is set from the certificate, replacing any value the client sent. When the certificate has no value for a header (for example no `O` in its subject), the header is removed, so the upstream never sees a client-supplied value.

### apip-mtls-auth parameters

| Parameter                          | Default | Required | Description                                                                                                                |
|------------------------------------|---------|----------|----------------------------------------------------------------------------------------------------------------------------|
| `error_response_code`              | 401     | false    | Response code to return if client certificate validation fails                                                             |
| `upstream_cert_header`             |         | false    | HTTP header name in which the client certificate in PEM format (urlencoded) will be made available to the upstream service |
| `upstream_cert_fingerprint_header` |         | false    | HTTP header name in which the client certificate fingerprint will be made available to the upstream service                |
| `upstream_cert_serial_header`      |         | false    | HTTP header name in which the client certificate serial number will be made available to the upstream service              |
| `upstream_cert_i_dn_header`        |         | false    | HTTP header name in which the client certificate issuer DN will be made available to the upstream service                  |
| `upstream_cert_s_dn_header`        |         | false    | HTTP header name in which the client certificate subject DN will be made available to the upstream service                 |
| `upstream_cert_cn_header`          |         | false    | HTTP header name in which the client certificate Common Name will be made available to the upstream service                |
| `upstream_cert_org_header`         |         | false    | HTTP header name in which the client certificate Organization will be made available to the upstream service               |

## apip-mtls-acl

`apip-mtls-acl` decides on a value `apip-mtls-auth` read from the client certificate. Name the header `apip-mtls-auth` puts that value in; here, the CN:

```yaml
plugins:
- name: apip-mtls-auth
  config:
    upstream_cert_cn_header: X-Client-CN
- name: apip-mtls-acl
  config:
    certificate_header_name: X-Client-CN
    allow:
    - client1.example
    - client2.example
```

The plugin never reads the header from the request, so a value the client sends has no effect. It takes the value `apip-mtls-auth` set for that header and answers 403 when:

- the value is not in `allow`, or is in `deny`;
- `apip-mtls-auth` did not set that header on the request: it is not enabled on the route or service, none of its `upstream_cert_*_header` settings has that name, or the certificate has no value for it.

Use either `allow` or `deny`, not both. With `allow`, only the listed values pass. With `deny`, every certificate passes except the listed ones.

### apip-mtls-acl parameters

| Parameter | Default | Required | Description |
| --- | --- | --- | --- |
| `certificate_header_name` | none | true | The header `apip-mtls-auth` sets with the certificate detail to check, as named in its `upstream_cert_*_header` settings |
| `hide_certificate_header` | false | false | Removes `certificate_header_name` from the request to the upstream service |
| `allow` | none | one of | Values allowed to pass; every other value is rejected |
| `deny` | none | one of | Values rejected; every other value passes |

## Development

Specs run with [Pongo](https://github.com/Kong/kong-pongo) against `veecode/kong`, through the adapter in [apip-plugins](https://github.com/veecode-gateway/apip-plugins/tree/main/tools/pongo):

```bash
../../tools/pongo/apip-pongo lint
../../tools/pongo/apip-pongo run
../../tools/pongo/apip-pongo down
```

The certificates in `spec/fixtures/certs/` are test-only, valid until 2126.

`spec/mtls/05-readme_spec.lua` fails when a configuration field is missing from its plugin's section of this README ([PDR-0008](https://github.com/veecode-gateway/apip-plugins/blob/main/docs/pdr/0008-plugin-documentation.md)): update the README in the same change as `schema.lua`.

## License

Copyright 2023 Björn Beskow, Callista Enterprise AB
Copyright 2024-2026 VeeCode

Licensed under the Apache License, Version 2.0 (the "License");
you may not use this file except in compliance with the License.
You may obtain a copy of the License at

<http://www.apache.org/licenses/LICENSE-2.0>

Unless required by applicable law or agreed to in writing, software
distributed under the License is distributed on an "AS IS" BASIS,
WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
See the License for the specific language governing permissions and
limitations under the License.
