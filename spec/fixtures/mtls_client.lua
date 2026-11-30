local helpers = require "spec.helpers"
local http = require "resty.http"
local ssl = require "ngx.ssl"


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
local function request(host, cert_name, headers)
  local httpc = http.new()
  httpc:set_timeout(5000)
  assert(httpc.sock:connect(helpers.get_proxy_ip(true), helpers.get_proxy_port(true)))
  if cert_name then
    assert(httpc.sock:setclientcert(client_cert(cert_name)))
  end
  assert(httpc.sock:sslhandshake(nil, host, false))

  local req_headers = { Host = host }
  for k, v in pairs(headers or {}) do
    req_headers[k] = v
  end
  local res = assert(httpc:request({ method = "GET", path = "/request", headers = req_headers }))
  local body = res:read_body()
  httpc:close()
  return res.status, body
end


return {
  CERTS = CERTS,
  request = request,
}
