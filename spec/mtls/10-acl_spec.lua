local helpers = require "spec.helpers"
local cjson = require "cjson"
local mtls_client = require "spec.fixtures.mtls_client"


local request = mtls_client.request

-- Subject CNs of the fixture certificates, both signed by the trusted CA.
local CLIENT = "client.example"   -- client.crt
local NO_ORG = "no-org.example"   -- client-no-org.crt


for _, strategy in helpers.all_strategies() do if strategy ~= "cassandra" then
  describe("apip-mtls-auth with apip-mtls-acl: (access) [#" .. strategy .. "]", function()

    lazy_setup(function()
      local bp = helpers.get_db_utils(strategy == "off" and "postgres" or strategy, nil,
                                      { "apip-mtls-auth", "apip-mtls-acl" })

      local function route(host, acl_config)
        local r = bp.routes:insert({ hosts = { host } })
        bp.plugins:insert {
          name = "apip-mtls-auth",
          route = { id = r.id },
          config = { upstream_cert_cn_header = "X-Client-CN" },
        }
        acl_config.certificate_header_name = "x-client-cn"
        bp.plugins:insert {
          name = "apip-mtls-acl",
          route = { id = r.id },
          config = acl_config,
        }
      end

      route("allow.test", { allow = { CLIENT } })
      route("deny.test", { deny = { CLIENT } })
      route("hide.test", { allow = { CLIENT }, hide_certificate_header = true })

      local other_header = bp.routes:insert({ hosts = { "other-header.test" } })
      bp.plugins:insert {
        name = "apip-mtls-auth",
        route = { id = other_header.id },
        config = { upstream_cert_cn_header = "X-Other-CN" },
      }
      bp.plugins:insert {
        name = "apip-mtls-acl",
        route = { id = other_header.id },
        config = { allow = { CLIENT }, certificate_header_name = "X-Client-CN" },
      }

      local acl_only = bp.routes:insert({ hosts = { "acl-only.test" } })
      bp.plugins:insert {
        name = "apip-mtls-acl",
        route = { id = acl_only.id },
        config = { allow = { CLIENT }, certificate_header_name = "X-Client-CN" },
      }

      assert(helpers.start_kong({
        database   = strategy,
        nginx_conf = "spec/fixtures/custom_nginx.template",
        plugins = "bundled,apip-mtls-auth,apip-mtls-acl",
        declarative_config = strategy == "off" and helpers.make_yaml_file() or nil,
        nginx_proxy_ssl_client_certificate = mtls_client.CERTS .. "ca.crt",
        nginx_proxy_ssl_verify_client = "optional",
      }))
    end)

    lazy_teardown(function()
      helpers.stop_kong(nil, true)
    end)


    describe("allow", function()
      it("lets a listed certificate through", function()
        local status, body = request("allow.test", "client")
        assert.equal(200, status)
        assert.equal(CLIENT, cjson.decode(body).headers["x-client-cn"])
      end)

      it("rejects a certificate that is not listed", function()
        local status, body = request("allow.test", "client-no-org")
        assert.equal(403, status)
        assert.same({ message = "You cannot consume this service" }, cjson.decode(body))
      end)

      it("rejects a certificate that is not listed when the client sends a listed CN header", function()
        local status = request("allow.test", "client-no-org", { ["X-Client-CN"] = CLIENT })
        assert.equal(403, status)
      end)

      it("leaves a request without a certificate to apip-mtls-auth", function()
        local status = request("allow.test", nil, { ["X-Client-CN"] = CLIENT })
        assert.equal(401, status)
      end)
    end)


    describe("deny", function()
      it("rejects a listed certificate", function()
        local status = request("deny.test", "client")
        assert.equal(403, status)
      end)

      it("lets a certificate that is not listed through", function()
        local status = request("deny.test", "client-no-org")
        assert.equal(200, status)
      end)

      it("rejects a listed certificate when the client sends another CN header", function()
        local status = request("deny.test", "client", { ["X-Client-CN"] = NO_ORG })
        assert.equal(403, status)
      end)
    end)


    describe("without a value from apip-mtls-auth", function()
      it("rejects when apip-mtls-auth sets another header", function()
        local status = request("other-header.test", "client", { ["X-Client-CN"] = CLIENT })
        assert.equal(403, status)
      end)

      it("rejects when apip-mtls-auth is not on the route", function()
        local status = request("acl-only.test", "client", { ["X-Client-CN"] = CLIENT })
        assert.equal(403, status)
      end)
    end)


    describe("hide_certificate_header", function()
      it("removes the header from the upstream request", function()
        local status, body = request("hide.test", "client")
        assert.equal(200, status)
        assert.is_nil(cjson.decode(body).headers["x-client-cn"])
      end)
    end)
  end)
end end
