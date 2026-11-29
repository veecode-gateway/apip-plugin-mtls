local helpers = require "spec.helpers"
local http = require "resty.http"
local ssl = require "ngx.ssl"
local cjson = require "cjson"


local PLUGIN_NAME = "mtls-auth"
local HOST = "mtls.test"
local CERTS = debug.getinfo(1, "S").source:sub(2):match("^(.*)/spec/") .. "/spec/fixtures/certs/"


local function read(name)
  local f = assert(io.open(CERTS .. name))
  local content = f:read("*a")
  f:close()
  return content
end


local function client_cert(name)
  return assert(ssl.parse_pem_cert(read(name .. ".crt"))),
         assert(ssl.parse_pem_priv_key(read(name .. ".key")))
end


-- resty.http 0.17 cannot send a client certificate, so the TLS handshake is
-- done on its socket before handing it the request.
local function request(cert_name, headers, host)
  local httpc = http.new()
  httpc:set_timeout(5000)
  assert(httpc.sock:connect(helpers.get_proxy_ip(true), helpers.get_proxy_port(true)))
  if cert_name then
    assert(httpc.sock:setclientcert(client_cert(cert_name)))
  end
  assert(httpc.sock:sslhandshake(nil, host or HOST, false))

  local req_headers = { Host = host or HOST }
  for k, v in pairs(headers or {}) do
    req_headers[k] = v
  end
  local res = assert(httpc:request({ method = "GET", path = "/request", headers = req_headers }))
  local body = res:read_body()
  httpc:close()
  return res.status, body
end


local function upstream_headers(body)
  return cjson.decode(body).headers
end


for _, strategy in helpers.all_strategies() do if strategy ~= "cassandra" then
  describe(PLUGIN_NAME .. ": (access) [#" .. strategy .. "]", function()

    lazy_setup(function()
      local bp = helpers.get_db_utils(strategy == "off" and "postgres" or strategy, nil, { PLUGIN_NAME })

      local route = bp.routes:insert({ hosts = { HOST } })
      bp.plugins:insert {
        name = PLUGIN_NAME,
        route = { id = route.id },
        config = {
          upstream_cert_header = "X-Client-Cert",
          upstream_cert_fingerprint_header = "X-Client-Fingerprint",
          upstream_cert_serial_header = "X-Client-Serial",
          upstream_cert_i_dn_header = "X-Client-Issuer-DN",
          upstream_cert_s_dn_header = "X-Client-Subject-DN",
          upstream_cert_cn_header = "X-Client-CN",
          upstream_cert_org_header = "X-Client-Org",
        },
      }

      local custom_code_route = bp.routes:insert({ hosts = { "custom-code.test" } })
      bp.plugins:insert {
        name = PLUGIN_NAME,
        route = { id = custom_code_route.id },
        config = { error_response_code = 403 },
      }

      assert(helpers.start_kong({
        database   = strategy,
        nginx_conf = "spec/fixtures/custom_nginx.template",
        plugins = "bundled," .. PLUGIN_NAME,
        declarative_config = strategy == "off" and helpers.make_yaml_file() or nil,
        nginx_proxy_ssl_client_certificate = CERTS .. "ca.crt",
        nginx_proxy_ssl_verify_client = "optional",
      }))
    end)

    lazy_teardown(function()
      helpers.stop_kong(nil, true)
    end)


    it("rejects a request without a client certificate", function()
      local status, body = request(nil)
      assert.equal(401, status)
      assert.same({
        error = "invalid_request",
        error_description = "mTLS client not provided or invalid",
      }, cjson.decode(body))
    end)

    it("returns the configured error code", function()
      local status = request(nil, nil, "custom-code.test")
      assert.equal(403, status)
    end)

    it("never lets a certificate from an untrusted CA through", function()
      local status = request("untrusted")
      assert.equal(400, status)
    end)

    it("forwards the certificate details to the upstream", function()
      local status, body = request("client")
      assert.equal(200, status)

      local h = upstream_headers(body)
      assert.equal("client.example", h["x-client-cn"])
      assert.equal("Example Org", h["x-client-org"])
      assert.equal("CN=client.example,O=Example Org", h["x-client-subject-dn"])
      assert.equal("CN=mtls-auth test CA", h["x-client-issuer-dn"])
      assert.matches("^%x+$", h["x-client-fingerprint"])
      assert.matches("^%x+$", h["x-client-serial"])
      assert.matches("BEGIN%%20CERTIFICATE", h["x-client-cert"])
    end)

    it("overwrites certificate headers sent by the client", function()
      local status, body = request("client", {
        ["X-Client-CN"] = "admin.example",
        ["X-Client-Org"] = "Spoofed Org",
      })
      assert.equal(200, status)

      local h = upstream_headers(body)
      assert.equal("client.example", h["x-client-cn"])
      assert.equal("Example Org", h["x-client-org"])
    end)

    it("removes a client-sent header the certificate has no value for", function()
      local status, body = request("client-no-org", { ["X-Client-Org"] = "Spoofed Org" })
      assert.equal(200, status)

      local h = upstream_headers(body)
      assert.equal("no-org.example", h["x-client-cn"])
      assert.is_nil(h["x-client-org"])
    end)
  end)
end end
