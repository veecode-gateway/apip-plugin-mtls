local schema_def = require "kong.plugins.apip-mtls-auth.schema"
local v = require("spec.helpers").validate_plugin_config_schema


describe("apip-mtls-auth: (schema)", function()

  it("defaults the error response code to 401", function()
    local config = assert(v({}, schema_def))
    assert.equal(401, config.config.error_response_code)
  end)

  it("accepts header names for every certificate field", function()
    assert(v({
      upstream_cert_header = "X-Client-Cert",
      upstream_cert_fingerprint_header = "X-Client-Fingerprint",
      upstream_cert_serial_header = "X-Client-Serial",
      upstream_cert_i_dn_header = "X-Client-Issuer-DN",
      upstream_cert_s_dn_header = "X-Client-Subject-DN",
      upstream_cert_cn_header = "X-Client-CN",
      upstream_cert_org_header = "X-Client-Org",
    }, schema_def))
  end)

  it("rejects a non-numeric error response code", function()
    local ok, err = v({ error_response_code = "nope" }, schema_def)
    assert.falsy(ok)
    assert.is_not_nil(err.config.error_response_code)
  end)

  it("cannot be scoped to a consumer", function()
    local ok, err = v({}, schema_def, { consumer = { id = "6ec4e8a3-0c3e-4a19-9c5f-2f2f2ba1c5a9" } })
    assert.falsy(ok)
    assert.is_not_nil(err.consumer)
  end)
end)
