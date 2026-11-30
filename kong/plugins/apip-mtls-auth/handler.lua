
local kong = kong
local MtlsAuth = {
  VERSION  = "1.0.0",
  PRIORITY = 1601,
}

-- utils
local function is_empty(s)
    return s == nil or s == ''
end

-- extract 'relative distinguished name' (which is a KEY=VALUE pair) from a 
-- distinguished name string, as given by start and end position
local function extract_and_add_rdn (t, dn, startPos, endPos)
	local delimiterPos, _ = string.find(dn, "=", startPos)
	if (delimiterPos)
	then
		local k = string.sub(dn, startPos, delimiterPos-1)
		local v = string.sub(dn, delimiterPos+1, endPos)
		t[k] = v
	end
end

-- parse a distinguished name string in rfc2253 format into map of 'relative distinguished names'
-- (i.e. KEY=VALUE pairs), allowing VALUEs to contain '\'-escaped comma characters
local function parse_dn (dn)
    local t={}
	local nextRdn = 1
	while(nextRdn <= #dn)
	do
		local endOfRdnPos, _ = string.find(dn, "[^\\],", nextRdn)
		if (endOfRdnPos == nil) then
			endOfRdnPos = #dn
		end
		extract_and_add_rdn (t, dn, nextRdn, endOfRdnPos)
		nextRdn = endOfRdnPos+2
	end
	return t
end

-- Sets the header to the value, or removes it when the certificate has no
-- value for it, so a client cannot supply its own. The value is also kept in
-- kong.ctx.shared.mtls_auth_headers, where apip-mtls-acl reads it.
local function forward(header, value)
    if is_empty(header) then
        return
    end
    if is_empty(value) then
        kong.service.request.clear_header(header)
    else
        kong.service.request.set_header(header, value)
        kong.ctx.shared.mtls_auth_headers[string.lower(header)] = value
    end
end

function MtlsAuth:access(config)
    if ngx.var.ssl_client_verify ~= "SUCCESS" then
        return kong.response.exit(config.error_response_code, [[{"error":"invalid_request", "error_description": "mTLS client not provided or invalid"}]], {
            ["Content-Type"] = "application/json"
        })
    end

    local cert_dn = parse_dn(ngx.var.ssl_client_s_dn)
    kong.ctx.shared.mtls_auth_headers = {}

    forward(config.upstream_cert_header, ngx.var.ssl_client_escaped_cert)
    forward(config.upstream_cert_fingerprint_header, ngx.var.ssl_client_fingerprint)
    forward(config.upstream_cert_serial_header, ngx.var.ssl_client_serial)
    forward(config.upstream_cert_i_dn_header, ngx.var.ssl_client_i_dn)
    forward(config.upstream_cert_s_dn_header, ngx.var.ssl_client_s_dn)
    forward(config.upstream_cert_cn_header, cert_dn["CN"])
    forward(config.upstream_cert_org_header, cert_dn["O"])
end

return MtlsAuth
