-- Every configuration field must be documented in its plugin's section of
-- README.md (PDR-0008 in apip-plugins), so the reference cannot fall behind
-- the schema.
local function readme()
  -- busted runs from Kong's directory; the README is two levels above this spec.
  local root = debug.getinfo(1, "S").source:match("^@(.*)/spec/[^/]+/[^/]+$")
  local fd = assert(io.open(root .. "/README.md"))
  local text = fd:read("*a")
  fd:close()
  return text
end

-- From the plugin's "## <name>" heading to the next "## " heading.
local function section(text, plugin)
  local start = assert(text:find("\n## " .. plugin .. "\n", 1, true), "no README section for " .. plugin)
  local stop = text:find("\n## ", start + 1, true)
  return text:sub(start, stop)
end

local function config_fields(schema)
  for _, field in ipairs(schema.fields) do
    if field.config then
      local names = {}
      for _, f in ipairs(field.config.fields) do
        names[#names + 1] = next(f)
      end
      return names
    end
  end
end


describe("README.md", function()
  local text = readme()

  for _, plugin in ipairs({ "apip-mtls-auth", "apip-mtls-acl" }) do
    it("documents every " .. plugin .. " configuration field in its section", function()
      local doc = section(text, plugin)
      local fields = config_fields(require("kong.plugins." .. plugin .. ".schema"))
      assert.is_true(#fields > 0)
      local missing = {}
      for _, name in ipairs(fields) do
        if not doc:find("`" .. name .. "`", 1, true) then
          missing[#missing + 1] = name
        end
      end
      assert.same({}, missing)
    end)
  end
end)
