local schema_def = require "kong.plugins.apip-mtls-acl.schema"
local v = require("spec.helpers").validate_plugin_config_schema


describe("apip-mtls-acl: (schema)", function()

  it("accepts an allow list", function()
    local config = assert(v({ allow = { "client.example" }, certificate_header_name = "X-Client-CN" }, schema_def))
    assert.is_false(config.config.hide_certificate_header)
  end)

  it("accepts a deny list", function()
    assert(v({ deny = { "client.example" }, certificate_header_name = "X-Client-CN" }, schema_def))
  end)

  it("requires the header name", function()
    local ok, err = v({ allow = { "client.example" } }, schema_def)
    assert.falsy(ok)
    assert.is_not_nil(err.config.certificate_header_name)
  end)

  it("requires an allow or a deny list", function()
    local ok = v({ certificate_header_name = "X-Client-CN" }, schema_def)
    assert.falsy(ok)
  end)

  it("rejects an allow and a deny list together", function()
    local ok = v({
      allow = { "client.example" },
      deny = { "other.example" },
      certificate_header_name = "X-Client-CN",
    }, schema_def)
    assert.falsy(ok)
  end)

  it("cannot be scoped to a consumer", function()
    local ok, err = v({ allow = { "client.example" }, certificate_header_name = "X-Client-CN" }, schema_def,
                      { consumer = { id = "6ec4e8a3-0c3e-4a19-9c5f-2f2f2ba1c5a9" } })
    assert.falsy(ok)
    assert.is_not_nil(err.consumer)
  end)
end)
