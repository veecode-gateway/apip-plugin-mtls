# apip-plugin-mtls-auth

Kong Gateway plugin `mtls-auth`: authenticates clients by their TLS client certificate and forwards certificate details to the upstream as headers. Kong OSS has no equivalent; the [mTLS plugin](https://docs.konghq.com/hub/kong-inc/mtls-auth/) is Enterprise-only.

This is the [VeeCode APIP](https://github.com/veecode-gateway) fork of [callistaenterprise/kong-plugin-mtls-auth](https://github.com/callistaenterprise/kong-plugin-mtls-auth), ported to the Kong 3.x plugin API. The Kong plugin name stays `mtls-auth`; the rock is `apip-plugin-mtls-auth`. Changes from upstream are in [CHANGELOG.md](CHANGELOG.md).

Certificate details can be used by the upstream service, or by other plugins such as [mtls-acl](https://github.com/callistaenterprise/kong-plugin-mtls-acl) to further limit access.

## Installation

The plugin ships in VeeCode APIP images through the `apip-plugins` bundle. To install it on another Kong 3.x:

```bash
luarocks install apip-plugin-mtls-auth
export KONG_PLUGINS=bundled,mtls-auth
```

## Kong settings

The plugin does not verify certificates itself: nginx does, and the plugin reads the result. Give nginx the CA that signs your client certificates, in `kong.conf` or as environment variables:

```pre
nginx_proxy_ssl_client_certificate = /path/to/client-ca.crt
nginx_proxy_ssl_verify_client = optional
```

`nginx_proxy_ssl_verify_client` applies to the whole proxy listener, not one route:

| Value | Request without a certificate | Request with a certificate the CA did not sign |
| --- | --- | --- |
| `optional` (recommended) | Reaches Kong; routes with `mtls-auth` answer `error_response_code` (401), other routes serve it | Rejected by nginx with 400 |
| `on` | Rejected by nginx with 400 on every route | Rejected by nginx with 400 |

Without these settings, every request to a route with `mtls-auth` gets `error_response_code`. For certificates signed by an intermediate CA, put the whole chain in the CA file and raise `nginx_proxy_ssl_verify_depth` (default 1).

## Configuration

To enable the plugin on one service:

```bash
curl -X POST http://localhost:8001/services/{ID}/plugins \
    --data "name=mtls-auth" \
    --data "config.upstream_cert_cn_header=X-Client-CN"
```

In declarative config:

```yaml
plugins:
- name: mtls-auth
  config:
    upstream_cert_cn_header: X-Client-CN
```

Every configured header is set from the certificate, replacing any value the client sent. When the certificate has no value for a header (for example no `O` in its subject), the header is removed, so the upstream never sees a client-supplied value.

### Parameters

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

## Development

Specs run with [Pongo](https://github.com/Kong/kong-pongo) against `veecode/kong`, through the adapter in [apip-plugins](https://github.com/veecode-gateway/apip-plugins/tree/main/tools/pongo):

```bash
../../tools/pongo/apip-pongo lint
../../tools/pongo/apip-pongo run
../../tools/pongo/apip-pongo down
```

The certificates in `spec/fixtures/certs/` are test-only, valid until 2126.

## License

Copyright 2023 Björn Beskow, Callista Enterprise AB

Licensed under the Apache License, Version 2.0 (the "License");
you may not use this file except in compliance with the License.
You may obtain a copy of the License at

<http://www.apache.org/licenses/LICENSE-2.0>

Unless required by applicable law or agreed to in writing, software
distributed under the License is distributed on an "AS IS" BASIS,
WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
See the License for the specific language governing permissions and
limitations under the License.
