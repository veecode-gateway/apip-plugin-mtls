local kong = kong

local MtlsAcl = {
  VERSION  = "1.0.0",
  PRIORITY = 950,
}

local function contains(tab, val)
    for _, value in ipairs(tab) do
        if value == val then
            return true
        end
    end
    return false
end

-- The value apip-mtls-auth took from the client certificate for this header.
-- Never read from the request: the client controls its headers.
local function certificate_value(header_name)
    local headers = kong.ctx.shared.mtls_auth_headers
    return headers and headers[string.lower(header_name)]
end

local function is_allowed(conf, value)
    if not value then
        return false
    end
    if conf.allow then
        return contains(conf.allow, value)
    end
    return not contains(conf.deny, value)
end

function MtlsAcl:access(conf)
    if not is_allowed(conf, certificate_value(conf.certificate_header_name)) then
        return kong.response.exit(403, {
            message = "You cannot consume this service"
        })
    end

    if conf.hide_certificate_header then
        kong.service.request.clear_header(conf.certificate_header_name)
    end
end

return MtlsAcl
