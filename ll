-- ========================================================================= --
-- 🔍 ZAYN FIREBASE HTTP SPY & CHAT PAYLOAD INSPECTOR (DELTA / UNIVERSAL)     --
-- Theme: Dark Obsidian + Cyan Frosted Glass | Zero-Conflict Hook            --
-- Monitors: Firebase RTDB (.json), Google Apps Script, Proxies & APIs      --
-- ========================================================================= --

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local CoreGui = game:GetService("CoreGui")

local UI_PARENT = (gethui and gethui()) or CoreGui

-- Cleanup Old Instance
local oldGui = UI_PARENT:FindFirstChild("ZaynFirebaseHttpSpy")
if oldGui then oldGui:Destroy() end

-- ========================================================================= --
-- [1] EXECUTOR CAPABILITY DETECTION
-- ========================================================================= --
local reqFn = (syn and syn.request)
    or (http and http.request)
    or http_request
    or (fluxus and fluxus.request)
    or request

local hookFn = hookfunction or replaceclosure
local copyFn = setclipboard or toclipboard or (syn and syn.write_clipboard)

if not reqFn then
    warn("[ZAYN HTTP SPY] Executor does not support HTTP request functions.")
    return
end

-- ========================================================================= --
-- [2] STATE & PALETTE
-- ========================================================================= --
local C = {
    Obsidian    = Color3.fromRGB(11, 13, 20),
    CardBg      = Color3.fromRGB(18, 22, 34),
    HeaderBg    = Color3.fromRGB(14, 17, 27),
    Cyan        = Color3.fromRGB(0, 225, 255),
    Midnight    = Color3.fromRGB(24, 34, 58),
    TextMain    = Color3.fromRGB(242, 246, 255),
    TextMuted   = Color3.fromRGB(150, 165, 195),
    Green200    = Color3.fromRGB(55, 235, 145),
    Amber429    = Color3.fromRGB(255, 195, 55),
    RedError    = Color3.fromRGB(255, 65, 85),
    Violet      = Color3.fromRGB(165, 75, 255)
}

local State = {
    Paused = false,
    FirebaseOnly = true,
    Logs = {},
    SelectedLog = nil,
    MaxLogs = 80
}

local function isFirebaseOrChatUrl(url)
    local u = string.lower(tostring(url or ""))
    return u:find("firebaseio%.com")
        or u:find("firebasedatabase%.app")
        or u:find("googleapis%.com")
        or u:find("script%.google%.com")
        or u:find("workers%.dev")
        or u:find("onrender%.com")
        or u:find("koyeb%.app")
end

local function extractShortPath(url)
    local clean = tostring(url or ""):gsub("%?.*$", "")
    local host, path = clean:match("^https?://([^/]+)(.*)$")
    if not host then return clean end
    if path == "" or path == "/" then return host end
    return path
end

local function getStatusColor(code)
    local n = tonumber(code) or 0
    if n >= 200 and n < 300 then
        return C.Green200, tostring(n) .. " OK"
    elseif n == 401 or n == 403 then
        return C.RedError, tostring(n) .. " AUTH/RULES"
    elseif n == 404 then
        return C.RedError, "404 NOT FOUND"
    elseif n == 429 then
        return C.Amber429, "429 RATE LIMIT"
    elseif n == 0 then
        return C.RedError, "NET ERR"
    else
        return C.Amber429, "HTTP " .. tostring(n)
    end
end

-- ========================================================================= --
-- [3] COMPACT OBSIDIAN & CYAN GLASS UI (MOBILE + DESKTOP)
-- ========================================================================= --
local sg = Instance.new("ScreenGui")
sg.Name = "ZaynFirebaseHttpSpy"
sg.ResetOnSpawn = false
sg.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
sg.Parent = UI_PARENT

-- Draggable Floating Toggle Pill
local toggleBtn = Instance.new("TextButton", sg)
toggleBtn.Name = "SpyToggle"
toggleBtn.Size = UDim2.new(0, 118, 0, 32)
toggleBtn.Position = UDim2.new(0.02, 0, 0.08, 0)
toggleBtn.BackgroundColor3 = C.Obsidian
toggleBtn.BackgroundTransparency = 0.08
toggleBtn.Text = "🔍 FB SPY [0]"
toggleBtn.Font = Enum.Font.GothamBlack
toggleBtn.TextSize = 10
toggleBtn.TextColor3 = C.Cyan
Instance.new("UICorner", toggleBtn).CornerRadius = UDim.new(0, 10)
local tStroke = Instance.new("UIStroke", toggleBtn)
tStroke.Color = C.Cyan
tStroke.Thickness = 1.4

-- Main Spy Panel (Compact 430 x 330)
local main = Instance.new("Frame", sg)
main.Name = "MainPanel"
main.Size = UDim2.new(0, 430, 0, 330)
main.Position = UDim2.new(0.5, -215, 0.5, -165)
main.BackgroundColor3 = C.Obsidian
main.BackgroundTransparency = 0.05
main.Visible = true
Instance.new("UICorner", main).CornerRadius = UDim.new(0, 14)
local mStroke = Instance.new("UIStroke", main)
mStroke.Color = C.Cyan
mStroke.Thickness = 1.5

-- Header Bar
local header = Instance.new("Frame", main)
header.Size = UDim2.new(1, 0, 0, 36)
header.BackgroundColor3 = C.HeaderBg
header.BackgroundTransparency = 0.1
Instance.new("UICorner", header).CornerRadius = UDim.new(0, 14)

local title = Instance.new("TextLabel", header)
title.Size = UDim2.new(0.5, 0, 1, 0)
title.Position = UDim2.new(0, 12, 0, 0)
title.BackgroundTransparency = 1
title.Text = "🔍 ZAYN FIREBASE HTTP SPY"
title.Font = Enum.Font.GothamBlack
title.TextSize = 11
title.TextColor3 = C.Cyan
title.TextXAlignment = Enum.TextXAlignment.Left

-- Top Control Buttons (FILTER | PAUSE | CLEAR | CLOSE)
local function makeTopBtn(xOff, w, text, col, cb)
    local b = Instance.new("TextButton", header)
    b.Size = UDim2.new(0, w, 0, 24)
    b.Position = UDim2.new(1, xOff, 0.5, -12)
    b.BackgroundColor3 = C.Midnight
    b.Text = text
    b.Font = Enum.Font.GothamBlack
    b.TextSize = 9
    b.TextColor3 = col
    Instance.new("UICorner", b).CornerRadius = UDim.new(0, 6)
    b.MouseButton1Click:Connect(function() cb(b) end)
    return b
end

local filterBtn = makeTopBtn(-204, 62, "FB ONLY", C.Green200, function(b)
    State.FirebaseOnly = not State.FirebaseOnly
    b.Text = State.FirebaseOnly and "FB ONLY" or "ALL HTTP"
    b.TextColor3 = State.FirebaseOnly and C.Green200 or C.Amber429
end)

local pauseBtn = makeTopBtn(-138, 52, "PAUSE", C.TextMain, function(b)
    State.Paused = not State.Paused
    b.Text = State.Paused and "RESUME" or "PAUSE"
    b.TextColor3 = State.Paused and C.Amber429 or C.TextMain
end)

local logScroll -- forward ref
local detailBox -- forward ref

makeTopBtn(-82, 46, "CLEAR", C.TextMuted, function()
    State.Logs = {}
    State.SelectedLog = nil
    toggleBtn.Text = "🔍 FB SPY [0]"
    if logScroll then
        for _, ch in ipairs(logScroll:GetChildren()) do
            if ch:IsA("TextButton") then ch:Destroy() end
        end
    end
    if detailBox then
        detailBox.Text = "Select any intercepted request above to inspect full URL, Method, Headers, Payload & Firebase Response..."
    end
end)

local unhookFn -- forward ref
makeTopBtn(-32, 24, "✕", C.RedError, function()
    if unhookFn then unhookFn() end
    sg:Destroy()
end)

-- Draggable Logic for Main Panel & Toggle Pill
local function makeDraggable(dragHandle, targetFrame)
    local dragging, dragStart, startPos = false, nil, nil
    dragHandle.InputBegan:Connect(function(ip)
        if ip.UserInputType == Enum.UserInputType.MouseButton1 or ip.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            dragStart = ip.Position
            startPos = targetFrame.Position
        end
    end)
    UserInputService.InputChanged:Connect(function(ip)
        if dragging and (ip.UserInputType == Enum.UserInputType.MouseMovement or ip.UserInputType == Enum.UserInputType.Touch) then
            local delta = ip.Position - dragStart
            targetFrame.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
        end
    end)
    UserInputService.InputEnded:Connect(function(ip)
        if ip.UserInputType == Enum.UserInputType.MouseButton1 or ip.UserInputType == Enum.UserInputType.Touch then
            dragging = false
        end
    end)
end

makeDraggable(header, main)
makeDraggable(toggleBtn, toggleBtn)

toggleBtn.MouseButton1Click:Connect(function()
    main.Visible = not main.Visible
end)

-- Upper Half: Intercepted Request Feed
logScroll = Instance.new("ScrollingFrame", main)
logScroll.Size = UDim2.new(1, -16, 0, 148)
logScroll.Position = UDim2.new(0, 8, 0, 42)
logScroll.BackgroundColor3 = C.CardBg
logScroll.BackgroundTransparency = 0.25
logScroll.ScrollBarThickness = 4
logScroll.ScrollBarImageColor3 = C.Cyan
logScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
logScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
Instance.new("UICorner", logScroll).CornerRadius = UDim.new(0, 10)

local logLayout = Instance.new("UIListLayout", logScroll)
logLayout.Padding = UDim.new(0, 4)
local logPad = Instance.new("UIPadding", logScroll)
logPad.PaddingTop = UDim.new(0, 4); logPad.PaddingBottom = UDim.new(0, 4)
logPad.PaddingLeft = UDim.new(0, 4); logPad.PaddingRight = UDim.new(0, 4)

-- Lower Half: Payload & Response Inspector + Copy Buttons
local inspectorFrame = Instance.new("Frame", main)
inspectorFrame.Size = UDim2.new(1, -16, 0, 126)
inspectorFrame.Position = UDim2.new(0, 8, 0, 196)
inspectorFrame.BackgroundColor3 = C.CardBg
inspectorFrame.BackgroundTransparency = 0.15
Instance.new("UICorner", inspectorFrame).CornerRadius = UDim.new(0, 10)
local iStroke = Instance.new("UIStroke", inspectorFrame)
iStroke.Color = C.Midnight
iStroke.Thickness = 1.2

local detailScroll = Instance.new("ScrollingFrame", inspectorFrame)
detailScroll.Size = UDim2.new(1, -12, 1, -34)
detailScroll.Position = UDim2.new(0, 6, 0, 4)
detailScroll.BackgroundTransparency = 1
detailScroll.ScrollBarThickness = 3
detailScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
detailScroll.CanvasSize = UDim2.new(0, 0, 0, 0)

detailBox = Instance.new("TextBox", detailScroll)
detailBox.Size = UDim2.new(1, -6, 0, 0)
detailBox.AutomaticSize = Enum.AutomaticSize.Y
detailBox.BackgroundTransparency = 1
detailBox.ClearTextOnFocus = false
detailBox.TextEditable = false
detailBox.MultiLine = true
detailBox.TextWrapped = true
detailBox.Font = Enum.Font.Code
detailBox.TextSize = 10
detailBox.TextColor3 = C.TextMain
detailBox.TextXAlignment = Enum.TextXAlignment.Left
detailBox.TextYAlignment = Enum.TextYAlignment.Top
detailBox.Text = "Waiting for Firebase / Chat HTTP traffic...\nTip: Send a message or open profile in KamaX HUB / Zayn Social to inspect live JSON payloads."

-- Bottom Action Strip (COPY FULL LOG | COPY PAYLOAD | COPY URL)
local function makeCopyBtn(xScale, wScale, label, getter)
    local b = Instance.new("TextButton", inspectorFrame)
    b.Size = UDim2.new(wScale, -4, 0, 22)
    b.Position = UDim2.new(xScale, 2, 1, -26)
    b.BackgroundColor3 = C.Midnight
    b.Text = label
    b.Font = Enum.Font.GothamBlack
    b.TextSize = 9
    b.TextColor3 = C.Cyan
    Instance.new("UICorner", b).CornerRadius = UDim.new(0, 6)
    b.MouseButton1Click:Connect(function()
        if not State.SelectedLog or not copyFn then return end
        local txt = getter(State.SelectedLog)
        if txt and txt ~= "" then
            copyFn(txt)
            local old = b.Text
            b.Text = "✓ COPIED"
            b.TextColor3 = C.Green200
            task.delay(0.9, function()
                if b and b.Parent then
                    b.Text = old
                    b.TextColor3 = C.Cyan
                end
            end)
        end
    end)
end

makeCopyBtn(0.00, 0.34, "📋 COPY FULL", function(l) return l.FullReport end)
makeCopyBtn(0.34, 0.33, "📦 COPY BODY", function(l) return l.ReqBody ~= "" and l.ReqBody or l.ResBody end)
makeCopyBtn(0.67, 0.33, "🔗 COPY URL",  function(l) return l.Url end)

-- ========================================================================= --
-- [4] LOG ENTRY RENDERER
-- ========================================================================= --
local function formatHeaders(hdrs)
    if type(hdrs) ~= "table" then return "{}" end
    local lines = {}
    for k, v in pairs(hdrs) do
        table.insert(lines, tostring(k) .. ": " .. tostring(v))
    end
    return #lines > 0 and table.concat(lines, "\n") or "{}"
end

local function appendLogEntry(entry)
    table.insert(State.Logs, entry)
    if #State.Logs > State.MaxLogs then
        table.remove(State.Logs, 1)
        local oldest = logScroll:FindFirstChildOfClass("TextButton")
        if oldest then oldest:Destroy() end
    end

    toggleBtn.Text = "🔍 FB SPY [" .. tostring(#State.Logs) .. "]"

    local statusCol, statusTag = getStatusColor(entry.StatusCode)
    local methodCol = (entry.Method == "GET") and C.Cyan
        or (entry.Method == "DELETE") and C.RedError
        or C.Violet

    local row = Instance.new("TextButton", logScroll)
    row.Size = UDim2.new(1, -4, 0, 26)
    row.BackgroundColor3 = Color3.fromRGB(24, 29, 44)
    row.Text = ""
    Instance.new("UICorner", row).CornerRadius = UDim.new(0, 6)

    local mLbl = Instance.new("TextLabel", row)
    mLbl.Size = UDim2.new(0, 48, 1, 0)
    mLbl.Position = UDim2.new(0, 6, 0, 0)
    mLbl.BackgroundTransparency = 1
    mLbl.Text = entry.Method
    mLbl.Font = Enum.Font.GothamBlack
    mLbl.TextSize = 9
    mLbl.TextColor3 = methodCol
    mLbl.TextXAlignment = Enum.TextXAlignment.Left

    local pLbl = Instance.new("TextLabel", row)
    pLbl.Size = UDim2.new(1, -158, 1, 0)
    pLbl.Position = UDim2.new(0, 56, 0, 0)
    pLbl.BackgroundTransparency = 1
    pLbl.Text = extractShortPath(entry.Url)
    pLbl.Font = Enum.Font.Code
    pLbl.TextSize = 9
    pLbl.TextColor3 = C.TextMain
    pLbl.TextTruncate = Enum.TextTruncate.AtEnd
    pLbl.TextXAlignment = Enum.TextXAlignment.Left

    local sLbl = Instance.new("TextLabel", row)
    sLbl.Size = UDim2.new(0, 96, 1, 0)
    sLbl.Position = UDim2.new(1, -102, 0, 0)
    sLbl.BackgroundTransparency = 1
    sLbl.Text = statusTag .. " (" .. tostring(entry.LatencyMs) .. "ms)"
    sLbl.Font = Enum.Font.GothamBold
    sLbl.TextSize = 8
    sLbl.TextColor3 = statusCol
    sLbl.TextXAlignment = Enum.TextXAlignment.Right

    row.MouseButton1Click:Connect(function()
        State.SelectedLog = entry
        detailBox.Text = entry.FullReport
        detailScroll.CanvasPosition = Vector2.new(0, 0)
    end)

    -- Auto-select first log if none selected
    if not State.SelectedLog then
        State.SelectedLog = entry
        detailBox.Text = entry.FullReport
    end
end

-- ========================================================================= --
-- [5] SAFE NON-DESTRUCTIVE HTTP REQUEST HOOK
-- ========================================================================= --
local originalRequest
local function handleInterceptedRequest(reqTable)
    if type(reqTable) ~= "table" or not reqTable.Url then
        return originalRequest(reqTable)
    end

    local url = tostring(reqTable.Url)
    local method = string.upper(tostring(reqTable.Method or "GET"))
    local reqBody = tostring(reqTable.Body or "")
    local reqHeaders = reqTable.Headers

    local t0 = os.clock()
    local response = originalRequest(reqTable)
    local elapsedMs = math.floor((os.clock() - t0) * 1000)

    if not State.Paused then
        if (not State.FirebaseOnly) or isFirebaseOrChatUrl(url) then
            local statusCode = (type(response) == "table" and response.StatusCode) or 0
            local resBody = (type(response) == "table" and tostring(response.Body or "")) or ""

            local report = table.concat({
                "=== [" .. method .. "] " .. url .. " ===",
                "Status: " .. tostring(statusCode) .. " | Latency: " .. tostring(elapsedMs) .. "ms",
                "--- REQUEST HEADERS ---",
                formatHeaders(reqHeaders),
                "--- REQUEST BODY ---",
                (reqBody ~= "" and reqBody or "<empty>"),
                "--- RESPONSE BODY ---",
                (resBody ~= "" and resBody or "<empty>")
            }, "\n")

            task.defer(function()
                if sg and sg.Parent then
                    appendLogEntry({
                        Method = method,
                        Url = url,
                        StatusCode = statusCode,
                        LatencyMs = elapsedMs,
                        ReqBody = reqBody,
                        ResBody = resBody,
                        FullReport = report
                    })
                end
            end)
        end
    end

    return response
end

if hookFn then
    originalRequest = hookFn(reqFn, newcclosure and newcclosure(handleInterceptedRequest) or handleInterceptedRequest)
    unhookFn = function()
        pcall(function()
            hookFn(reqFn, originalRequest)
        end)
    end
else
    -- Fallback wrapper if hookfunction is unavailable on mobile executor
    originalRequest = reqFn
    local wrapped = handleInterceptedRequest
    if syn and syn.request then syn.request = wrapped end
    if http and http.request then http.request = wrapped end
    if getgenv then
        getgenv().request = wrapped
        getgenv().http_request = wrapped
    end
    unhookFn = function()
        if syn and syn.request then syn.request = originalRequest end
        if http and http.request then http.request = originalRequest end
        if getgenv then
            getgenv().request = originalRequest
            getgenv().http_request = originalRequest
        end
    end
end
