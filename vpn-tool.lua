#!/usr/bin/env lua

local BASE_URL = "https://vpn-data-cleaner-api--hb044082.replit.app"
local VERSION = "1.0.0"

local HOME = os.getenv("HOME") or "."
local CONFIG_DIR = HOME .. "/.vpn-tool"
local PIN_FILE = CONFIG_DIR .. "/pin"
local SESSION_FILE = CONFIG_DIR .. "/session"

local function shell_quote(value)
    return "'" .. tostring(value):gsub("'", "'\\''") .. "'"
end

local function ensure_config()
    os.execute("mkdir -p " .. shell_quote(CONFIG_DIR))
    os.execute("chmod 700 " .. shell_quote(CONFIG_DIR))
end

local function file_exists(path)
    local file = io.open(path, "r")
    if file then
        file:close()
        return true
    end
    return false
end

local function read_file(path)
    local file = io.open(path, "r")
    if not file then
        return nil
    end

    local value = file:read("*a")
    file:close()

    return value:gsub("%s+$", "")
end

local function write_file(path, value)
    ensure_config()

    local file, err = io.open(path, "w")
    if not file then
        print("Error: " .. tostring(err))
        return false
    end

    file:write(value)
    file:close()

    os.execute("chmod 600 " .. shell_quote(path))
    return true
end

local function remove_file(path)
    os.remove(path)
end

local function valid_pin(pin)
    return pin and pin:match("^%d%d%d%d$") ~= nil
end

local function prompt(message)
    io.write(message)
    io.flush()
    return io.read("*l")
end

local function require_login()
    if not file_exists(SESSION_FILE) then
        print("Not logged in.")
        print("Run: vpn-tool auth login")
        return false
    end

    return true
end

local function check_pin(message)
    if not file_exists(PIN_FILE) then
        print("No PIN registered.")
        print("Run: vpn-tool auth register")
        return false
    end

    local pin = prompt(message)
    local saved_pin = read_file(PIN_FILE)

    if pin ~= saved_pin then
        print("Incorrect PIN.")
        return false
    end

    return true
end

-- Equivalent shell command:
-- curl -sS "https://vpn-data-cleaner-api--hb044082.replit.app/api/..."
local function api_get(endpoint)
    local command =
        "curl -sS --connect-timeout 20 "
        .. shell_quote(BASE_URL .. endpoint)

    return os.execute(command)
end

-- Equivalent shell command:
-- curl -sS -X POST \
--   -H "Content-Type: application/json" \
--   -d '{}' \
--   "https://vpn-data-cleaner-api--hb044082.replit.app/api/..."
local function api_post(endpoint, data)
    local command =
        "curl -sS -X POST "
        .. "-H " .. shell_quote("Content-Type: application/json") .. " "
        .. "-d " .. shell_quote(data) .. " "
        .. shell_quote(BASE_URL .. endpoint)

    return os.execute(command)
end

local function show_help()
    print([[
vpn-tool ]] .. VERSION .. [[

Commands:

  vpn-tool auth help
  vpn-tool auth register
  vpn-tool auth login
  vpn-tool auth status
  vpn-tool auth reset
  vpn-tool auth logout
  vpn-tool auth remove

  vpn-tool countries
  vpn-tool connect --country US
  vpn-tool status
  vpn-tool ip
  vpn-tool disconnect
  vpn-tool health

Version:

  vpn-tool --version
  vpn-tool version
]])
end

local function auth_help()
    print([[
Authentication commands:

  vpn-tool auth help
  vpn-tool auth register
  vpn-tool auth login
  vpn-tool auth status
  vpn-tool auth reset
  vpn-tool auth logout
  vpn-tool auth remove
]])
end

local function auth_register()
    if file_exists(PIN_FILE) then
        print("PIN already registered.")
        print("Run: vpn-tool auth reset")
        return
    end

    local pin = prompt("Enter new PIN: ")

    if not valid_pin(pin) then
        print("PIN must be exactly 4 digits.")
        return
    end

    local confirm = prompt("Confirm new PIN: ")

    if pin ~= confirm then
        print("PIN confirmation does not match.")
        return
    end

    write_file(PIN_FILE, pin)
    print("PIN registered successfully.")
end

local function auth_login()
    if not check_pin("Enter PIN to login: ") then
        return
    end

    write_file(SESSION_FILE, tostring(os.time()))
    print("Login successful.")
end

local function auth_status()
    if not check_pin("Enter PIN to status: ") then
        return
    end

    print("PIN registered: " .. tostring(file_exists(PIN_FILE)))
    print("Session active: " .. tostring(file_exists(SESSION_FILE)))
end

local function auth_reset()
    if not check_pin("Enter PIN to reset: ") then
        return
    end

    local pin = prompt("Enter new PIN: ")

    if not valid_pin(pin) then
        print("PIN must be exactly 4 digits.")
        return
    end

    local confirm = prompt("Confirm new PIN: ")

    if pin ~= confirm then
        print("PIN confirmation does not match.")
        return
    end

    write_file(PIN_FILE, pin)
    print("PIN reset successfully.")
end

local function auth_logout()
    if not check_pin("Enter PIN to logout: ") then
        return
    end

    remove_file(SESSION_FILE)
    print("Logged out successfully.")
end

local function auth_remove()
    if not check_pin("Enter PIN to remove: ") then
        return
    end

    local confirm = prompt("Type REMOVE to continue: ")

    if confirm ~= "REMOVE" then
        print("Remove cancelled.")
        return
    end

    remove_file(PIN_FILE)
    remove_file(SESSION_FILE)

    print("PIN and session removed.")
end

local args = arg

if #args == 0 or args[1] == "--help" or args[1] == "-h" then
    show_help()

elseif args[1] == "--version" or args[1] == "version" then
    print("vpn-tool " .. VERSION)

elseif args[1] == "auth" then
    local command = args[2] or "help"

    if command == "help" then
        auth_help()
    elseif command == "register" then
        auth_register()
    elseif command == "login" then
        auth_login()
    elseif command == "status" then
        auth_status()
    elseif command == "reset" then
        auth_reset()
    elseif command == "logout" then
        auth_logout()
    elseif command == "remove" then
        auth_remove()
    else
        print("Unknown auth command: " .. command)
        auth_help()
    end

elseif args[1] == "countries" then
    api_get("/api/vpn/countries")

elseif args[1] == "status" then
    api_get("/api/vpn/status")

elseif args[1] == "ip" then
    api_get("/api/vpn/ip")

elseif args[1] == "health" then
    api_get("/api/healthz")

elseif args[1] == "disconnect" then
    if require_login() then
        -- Equivalent shell command:
        -- curl -sS -X POST \
        --   -H "Content-Type: application/json" \
        --   -d '{}' \
        --   "$BASE_URL/api/vpn/disconnect"
        api_post("/api/vpn/disconnect", "{}")
    end

elseif args[1] == "connect" then
    if not require_login() then
        os.exit(1)
    end

    local country = nil

    if args[2] == "--country" or args[2] == "-c" then
        country = args[3]
    end

    if not country then
        print("Error: --country is required.")
        print("Example: vpn-tool connect --country US")
        os.exit(1)
    end

    country = country:upper()

    if not country:match("^[A-Z][A-Z]$") then
        print("Country must be a 2-letter country code.")
        os.exit(1)
    end

    -- Equivalent shell command:
    -- COUNTRY=US
    -- curl -sS -X POST \
    --   -H "Content-Type: application/json" \
    --   -d "{\"countryCode\":\"$COUNTRY\"}" \
    --   "$BASE_URL/api/vpn/connect"
    local data = '{"countryCode":"' .. country .. '"}'
    api_post("/api/vpn/connect", data)

else
    print("Unknown command: " .. args[1])
    show_help()
    os.exit(1)
end
