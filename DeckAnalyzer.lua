-- ScrollVault Commander Analyzer

local SIMULATION_ITERATIONS = 500
local TILE_SCALE = {8.00, 0.50, 6.00}
local UI_HEIGHT = 0.12
local TEXT_HEIGHT = 0.17

local DECK_POSITION      = { 0.78, 0.30, -0.62}
local COMMANDER_POSITION = { 0.26, 0.30, -0.62}
local PARTNER_POSITION   = {-0.26, 0.30, -0.62}
local COMPANION_POSITION = {-0.78, 0.30, -0.62}

local RESULT_POSITION  = {0.00, UI_HEIGHT, 0.20}
local ANALYZE_POSITION = {0.00, UI_HEIGHT, 0.82}

local PANEL_SCALE      = {0.30, 0.30, 0.30}
local TEXT_SCALE       = {0.30, 0.30, 0.30}
local ANALYZE_SCALE    = {0.26, 0.26, 0.26}

local SCRYFALL_COLLECTION_URL =
    "https://scrollvault.net/tools/commander-bracket/scryfall-proxy.php?endpoint=collection"

local SPELLBOOK_ESTIMATE_URL =
    "https://scrollvault.net/tools/commander-bracket/spellbook-proxy.php?endpoint=estimate-bracket"

local SPELLBOOK_COMBOS_URL =
    "https://scrollvault.net/tools/commander-bracket/spellbook-proxy.php?endpoint=find-my-combos"

local COLOR_PURPLE      = {0.55, 0.30, 1.00}
local COLOR_DARK_PURPLE = {0.24, 0.08, 0.33}
local COLOR_WHITE       = {1.00, 1.00, 1.00}
local COLOR_BLACK       = {0.04, 0.04, 0.04}
local COLOR_DARK_GRAY   = {0.16, 0.16, 0.16}
local COLOR_ORANGE      = {1.00, 0.60, 0.20}
local COLOR_RED         = {1.00, 0.25, 0.25}
local COLOR_PANEL       = {0.88, 0.88, 0.88, 1.00}

local ANALYSIS_SERIAL = 0

function onLoad()
    self.setName("ScrollVault Commander Analyzer")
    self.setDescription(
        "Place the library, Commander, optional second Commander, and optional Companion in the slots, then press ANALYZE."
    )
    self.setScale(TILE_SCALE)
    createSnapPoints()
    renderIdlePanel()
end

function createSnapPoints()
    self.setSnapPoints({
        {position = DECK_POSITION,      rotation = {0,0,0}, rotation_snap = true},
        {position = COMMANDER_POSITION, rotation = {0,0,0}, rotation_snap = true},
        {position = PARTNER_POSITION,   rotation = {0,0,0}, rotation_snap = true},
        {position = COMPANION_POSITION, rotation = {0,0,0}, rotation_snap = true}
    })
end

function noop()
end

function createCommonInterface()
    self.clearButtons()

    self.createButton({
        click_function = "analyzeDeck",
        function_owner = self,
        label = "ANALYZE",
        position = ANALYZE_POSITION,
        rotation = {0,0,0},
        width = 1100,
        height = 250,
        font_size = 140,
        scale = ANALYZE_SCALE,
        color = {0.25, 0.08, 0.40, 1},
        font_color = COLOR_WHITE,
        hover_color = {0.45, 0.15, 0.65, 1},
        press_color = {0.65, 0.25, 0.90, 1},
        tooltip = "Analyze this Commander deck."
    })
end

function buildInterface(panelText, panelTooltip, panelFontColor)
    createCommonInterface()

    panelText = panelText or "PLACE YOUR DECK AND COMMANDER ABOVE"
    panelTooltip = panelTooltip or "ScrollVault Commander Analyzer"
    panelFontColor = panelFontColor or COLOR_BLACK

    self.createButton({
        click_function = "noop",
        function_owner = self,
        label = panelText,
        position = RESULT_POSITION,
        rotation = {0,0,0},
        width = 3500,
        height = 1600,
        font_size = 105,
        scale = PANEL_SCALE,
        color = COLOR_PANEL,
        font_color = panelFontColor,
        hover_color = COLOR_PANEL,
        press_color = COLOR_PANEL,
        tooltip = panelTooltip
    })
end

function renderIdlePanel()
    buildInterface(
        "SCROLLVAULT COMMANDER ANALYZER\n\n" ..
        "Place the cards in the marked slots.\n\n" ..
        "Press ANALYZE when ready.",
        "Ready to analyze a Commander deck.",
        COLOR_BLACK
    )
end

function renderAnalyzingPanel()
    buildInterface(
        "ANALYZING DECK...\n\n" ..
        tostring(SIMULATION_ITERATIONS) ..
        " simulated games\n\nPlease wait.",
        "ScrollVault analysis is currently running.",
        COLOR_DARK_PURPLE
    )
end

function renderErrorPanel(title, detail)
    buildInterface(
        "ERROR\n\n" .. tostring(title) .. "\n\n" .. tostring(detail),
        tostring(detail),
        COLOR_RED
    )
end

function getCdeAt(relativePosition, boxSize, requiredType)
    local worldPosition = self.positionToWorld(relativePosition)

    local hits = Physics.cast({
        origin = worldPosition,
        direction = {0,1,0},
        max_distance = 0,
        type = 3,
        size = boxSize or {0.50, 1.50, 0.65},
        debug = false
    })

    for _, hit in ipairs(hits) do
        local object = hit.hit_object
        if object ~= nil and object ~= self then
            if requiredType == nil then
                if object.type == "Deck" or object.type == "Card" then
                    return object
                end
            elseif object.type == requiredType then
                return object
            end
        end
    end
    return nil
end

function analyzeDeck(obj, playerColor, altClick)
    playerColor = playerColor or "White"

    ANALYSIS_SERIAL = ANALYSIS_SERIAL + 1
    local serial = ANALYSIS_SERIAL

    local deck = getCdeAt(DECK_POSITION, {0.56,2.00,0.72}, "Deck")
    local commander = getCdeAt(COMMANDER_POSITION, {0.50,1.00,0.68}, "Card")
    local partner = getCdeAt(PARTNER_POSITION, {0.50,1.00,0.68}, "Card")
    local companion = getCdeAt(COMPANION_POSITION, {0.50,1.00,0.68}, "Card")

    if deck == nil then
        renderErrorPanel("NO DECK", "No library was found in the DECK slot.")
        printToColor(
            "[ScrollVault] ERROR: No library found in the DECK slot.",
            playerColor,
            COLOR_RED
        )
        return
    end

    if commander == nil then
        renderErrorPanel("NO COMMANDER", "No card was found in the COMMANDER slot.")
        printToColor(
            "[ScrollVault] ERROR: No card found in the COMMANDER slot.",
            playerColor,
            COLOR_RED
        )
        return
    end

    renderAnalyzingPanel()

    local libraryCards = {}
    for _, card in ipairs(deck.getObjects()) do
        table.insert(libraryCards, cleanCardName(card.name))
    end

    local commanderName = cleanCardName(commander.getName())
    local partnerName = partner ~= nil and cleanCardName(partner.getName()) or nil
    local companionName = companion ~= nil and cleanCardName(companion.getName()) or nil

    local commanderCount = partnerName ~= nil and 2 or 1
    local totalCards = #libraryCards + commanderCount

    if totalCards ~= 100 then
        printToColor(
            "[ScrollVault] WARNING: " ..
            tostring(totalCards) ..
            " cards detected in the Commander deck. Expected 100 including Commander(s).",
            playerColor,
            COLOR_ORANGE
        )
    end

    local entries = buildEntries(libraryCards)

    local context = {
        serial = serial,
        playerColor = playerColor,
        entries = entries,
        commanderName = commanderName,
        partnerName = partnerName,
        companionName = companionName,
        libraryCount = #libraryCards,
        totalDeckCount = totalCards,
        scryfallMap = {},
        scryfallReady = false,
        spellbookEstimateReady = false,
        spellbookCombosReady = false,
        spellbookEstimate = nil,
        spellbookCombos = {},
        analysisStarted = false
    }

    printToColor(
        "[ScrollVault] Analyzing deck...",
        playerColor,
        COLOR_PURPLE
    )

    requestScryfallData(context)

    local payload = buildSpellbookPayload(
        entries,
        commanderName,
        partnerName
    )

    requestSpellbookEstimate(payload, context)
    requestSpellbookCombos(payload, context)
end

function buildEntries(libraryCards)
    local counts = {}
    for _, name in ipairs(libraryCards) do
        counts[name] = (counts[name] or 0) + 1
    end

    local names = {}
    for name, _ in pairs(counts) do
        table.insert(names, name)
    end

    table.sort(names, function(a,b)
        return string.lower(a) < string.lower(b)
    end)

    local entries = {}
    for _, name in ipairs(names) do
        table.insert(entries, {name = name, count = counts[name]})
    end
    return entries
end

function buildSpellbookPayload(entries, commanderName, partnerName)
    local commanders = {
        {card = commanderName, quantity = 1}
    }

    if partnerName ~= nil then
        table.insert(commanders, {card = partnerName, quantity = 1})
    end

    local main = {}
    for _, entry in ipairs(entries) do
        table.insert(main, {card = entry.name, quantity = entry.count})
    end

    return {
        commanders = commanders,
        main = main
    }
end

function requestScryfallData(context)
    local names = {}

    for _, entry in ipairs(context.entries) do
        table.insert(names, entry.name)
    end

    table.insert(names, context.commanderName)

    if context.partnerName ~= nil then
        table.insert(names, context.partnerName)
    end

    if context.companionName ~= nil then
        table.insert(names, context.companionName)
    end

    local uniqueNames = {}
    local seen = {}

    for _, name in ipairs(names) do
        local key = string.lower(name)
        if not seen[key] then
            seen[key] = true
            table.insert(uniqueNames, name)
        end
    end

    context.scryfallRequested = uniqueNames
    context.scryfallPending = 0
    context.scryfallFailed = 0

    local index = 1
    while index <= #uniqueNames do
        local batch = {}
        for i = index, math.min(index + 74, #uniqueNames) do
            table.insert(batch, uniqueNames[i])
        end

        context.scryfallPending = context.scryfallPending + 1
        requestScryfallBatch(batch, context)
        index = index + 75
    end
end

function requestScryfallBatch(names, context)
    local identifiers = {}

    for _, name in ipairs(names) do
        local lookupName = name
        local split = string.find(lookupName, " // ", 1, true)

        if split ~= nil then
            lookupName = string.sub(lookupName, 1, split - 1)
        end

        table.insert(identifiers, {name = lookupName})
    end

    WebRequest.custom(
        SCRYFALL_COLLECTION_URL,
        "POST",
        true,
        JSON.encode({identifiers = identifiers}),
        {
            ["Content-Type"] = "application/json",
            ["Accept"] = "application/json"
        },
        function(request)
            handleScryfallBatch(request, context)
        end
    )
end

function handleScryfallBatch(request, context)
    if context.serial ~= ANALYSIS_SERIAL then
        return
    end

    if request.is_error or request.response_code ~= 200 then
        context.scryfallFailed = context.scryfallFailed + 1
    else
        local ok, data = pcall(function()
            return JSON.decode(request.text)
        end)

        if ok and data ~= nil then
            for _, card in ipairs(data.data or {}) do
                storeScryfallCard(context.scryfallMap, card)
            end
        else
            context.scryfallFailed = context.scryfallFailed + 1
        end
    end

    context.scryfallPending = context.scryfallPending - 1

    if context.scryfallPending <= 0 then
        context.scryfallReady = true
        checkScryfallResults(context)
        tryStartAnalysis(context)
    end
end

function storeScryfallCard(cardMap, card)
    if card == nil or card.name == nil then
        return
    end

    cardMap[string.lower(card.name)] = card

    if
        card.card_faces ~= nil
        and #card.card_faces > 0
        and card.card_faces[1].name ~= nil
    then
        cardMap[string.lower(card.card_faces[1].name)] = card
    end

    if card._sv_alias ~= nil then
        cardMap[string.lower(tostring(card._sv_alias))] = card
    end
end

function checkScryfallResults(context)
    local unresolved = {}

    for _, name in ipairs(context.scryfallRequested) do
        if findCardInMap(context.scryfallMap, name) == nil then
            table.insert(unresolved, name)
        end
    end

    context.unresolvedCards = unresolved

    if #unresolved > 0 then
        printToColor(
            "[ScrollVault] WARNING: " ..
            tostring(#unresolved) ..
            " card name" ..
            (#unresolved == 1 and "" or "s") ..
            " could not be resolved by Scryfall.",
            context.playerColor,
            COLOR_ORANGE
        )
    end
end


function requestSpellbookEstimate(payload, context)
    WebRequest.custom(
        SPELLBOOK_ESTIMATE_URL,
        "POST",
        true,
        JSON.encode(payload),
        {
            ["Content-Type"] = "application/json",
            ["Accept"] = "application/json"
        },
        function(request)
            handleEstimateResponse(request, context)
        end
    )
end

function handleEstimateResponse(request, context)
    if context.serial ~= ANALYSIS_SERIAL then
        return
    end

    context.spellbookEstimateReady = true

    if not request.is_error and request.response_code == 200 then
        local ok, data = pcall(function()
            return JSON.decode(request.text)
        end)

        if ok then
            context.spellbookEstimate = data
        end
    else
        printToColor(
            "[ScrollVault] WARNING: Commander Spellbook estimate unavailable.",
            context.playerColor,
            COLOR_ORANGE
        )
    end

    tryStartAnalysis(context)
end

function requestSpellbookCombos(payload, context)
    WebRequest.custom(
        SPELLBOOK_COMBOS_URL,
        "POST",
        true,
        JSON.encode(payload),
        {
            ["Content-Type"] = "application/json",
            ["Accept"] = "application/json"
        },
        function(request)
            handleCombosResponse(request, context)
        end
    )
end

function handleCombosResponse(request, context)
    if context.serial ~= ANALYSIS_SERIAL then
        return
    end

    context.spellbookCombosReady = true
    local included = {}

    if not request.is_error and request.response_code == 200 then
        local ok, data = pcall(function()
            return JSON.decode(request.text)
        end)

        if
            ok
            and data ~= nil
            and data.results ~= nil
            and data.results.included ~= nil
        then
            included = data.results.included
        end
    else
        printToColor(
            "[ScrollVault] WARNING: Commander Spellbook combo lookup unavailable.",
            context.playerColor,
            COLOR_ORANGE
        )
    end

    context.spellbookCombos = included
    tryStartAnalysis(context)
end

function tryStartAnalysis(context)
    if context.serial ~= ANALYSIS_SERIAL then return end
    if context.analysisStarted then return end
    if not context.scryfallReady then return end
    if not context.spellbookCombosReady then return end
    if not context.spellbookEstimateReady then return end

    context.analysisStarted = true

    local clock = runGoldfishClock(context)

    if clock == nil then
        renderErrorPanel(
            "SIMULATION FAILED",
            "The goldfish simulator could not build the deck."
        )

        printToColor(
            "[ScrollVault] ERROR: Goldfish simulation failed.",
            context.playerColor,
            COLOR_RED
        )
        return
    end

    context.goldfishClock = clock

    local analysis = buildBracketAnalysis(context, clock)
    local result = determineBracketCore(analysis)

    context.analysis = analysis
    context.result = result

    result.whyLines = buildWhyBracket(context, analysis, result)
    result.detectedLines = buildDetected(context, analysis, result)

    renderResultPanel(context, analysis, result)

    printToAll(
        "[ScrollVault] " ..
        tostring(context.playerColor) ..
        ": B" ..
        tostring(result.bracket.num) ..
        " - " ..
        tostring(result.bracket.name) ..
        " | Power " ..
        string.format("%.1f", result.powerLevel) ..
        "/10",
        playerColorRgb(context.playerColor)
    )
end

local BIG_ROCKS = {
    ["sol ring"] = 2,
    ["mana crypt"] = 2,
    ["gilded lotus"] = 3,
    ["thran dynamo"] = 3
}

local BURST_ROCKS = {
    ["mana vault"] = 3,
    ["grim monolith"] = 3,
    ["basalt monolith"] = 3
}

local LAND_MANA = {
    ["ancient tomb"] = 2
}

function oracleHasLandRamp(oracle)
    for sentence in string.gmatch(oracle, "[^%.]+") do
        local hasSearch =
            string.find(sentence, "search your library for", 1, true) ~= nil
            or string.find(sentence, "search your libraries for", 1, true) ~= nil

        if hasSearch then
            local hasLand =
                string.find(sentence, "land", 1, true) ~= nil

            local hasDestination =
                string.find(sentence, "battlefield", 1, true) ~= nil
                or string.find(sentence, "hand", 1, true) ~= nil

            if hasLand and hasDestination then
                return true
            end
        end
    end

    return false
end

function oracleIsTutor(oracle, isLandRamp)
    if isLandRamp then
        return false
    end

    for line in string.gmatch(oracle, "[^\n]+") do
        local pos = string.find(line, "search your library for a ", 1, true)

        if pos == nil then
            pos = string.find(line, "search your library for an ", 1, true)
        end

        if pos ~= nil then
            local remainder = string.sub(line, pos)

            if string.find(remainder, "land", 1, true) == nil then
                return true
            end
        end
    end

    return false
end

function detectDrawCount(oracle)
    local patterns = {
        {text = "draw four cards", value = 4},
        {text = "draws four cards", value = 4},
        {text = "draw three cards", value = 3},
        {text = "draws three cards", value = 3},
        {text = "draw two cards", value = 2},
        {text = "draws two cards", value = 2},
        {text = "draw one card", value = 1},
        {text = "draws one card", value = 1},
        {text = "draw a card", value = 1},
        {text = "draws a card", value = 1},
        {text = "draw x cards", value = 2},
        {text = "draws x cards", value = 2}
    }

    for _, pattern in ipairs(patterns) do
        if string.find(oracle, pattern.text, 1, true) ~= nil then
            return pattern.value
        end
    end

    return 0
end

function oracleIsInteraction(oracle, typeLine)
    if oracle == "" then
        return false
    end

    local patterns = {
        "counter target spell",
        "counter target activated",
        "counter target triggered",
        "destroy target",
        "exile target",
        "return target",
        "target creature gets -",
        "damage to any target",
        "damage to target creature",
        "damage to target permanent",
        "each creature gets -",
        "destroy all creatures",
        "exile all creatures",
        "destroy all nonland",
        "exile all nonland",
        "all creatures get -"
    }

    for _, pattern in ipairs(patterns) do
        if string.find(oracle, pattern, 1, true) ~= nil then
            return true
        end
    end

    return false
end

function makeGoldfishProfile(card, fallbackName)
    local originalName =
        card.original_name
        or card.name
        or fallbackName
        or ""

    local name = string.lower(originalName)
    local typeLine = string.lower(card.type_line or "")
    local oracle = string.lower(getOracleText(card))

    local profile = {
        name = name,
        displayName = card.name or fallbackName or name,
        cmc = tonumber(card.cmc) or 0,

        land =
            string.find(typeLine, "land", 1, true) ~= nil
            and string.find(typeLine, "//", 1, true) == nil,

        creature = string.find(typeLine, "creature", 1, true) ~= nil,
        artifact = string.find(typeLine, "artifact", 1, true) ~= nil,

        instantSorcery =
            string.find(typeLine, "instant", 1, true) ~= nil
            or string.find(typeLine, "sorcery", 1, true) ~= nil,

        power = 0,
        rockMana = 0,
        burstMana = 0,
        landMana = 1,
        landRamp = false,
        draw = 0,
        tutor = false,
        cantripDig = 0,
        interaction = false
    }

    if profile.creature then
        profile.power = tonumber(card.power) or 0
    end

    if profile.land then
        profile.landMana = LAND_MANA[name] or 1
        return profile
    end

    if BIG_ROCKS[name] ~= nil then
        profile.rockMana = BIG_ROCKS[name]
    elseif BURST_ROCKS[name] ~= nil then
        profile.burstMana = BURST_ROCKS[name]
    elseif
        string.find(oracle, "{t}: add", 1, true) ~= nil
        and (profile.artifact or profile.creature)
    then
        profile.rockMana = 1
    end

    profile.landRamp = oracleHasLandRamp(oracle)
    profile.draw = detectDrawCount(oracle)
    profile.tutor = oracleIsTutor(oracle, profile.landRamp)
    profile.interaction = oracleIsInteraction(oracle, typeLine)

    if profile.instantSorcery and profile.cmc <= 2 then
        if
            string.find(oracle, "look at the top", 1, true) ~= nil
            or string.find(oracle, "scry", 1, true) ~= nil
            or string.find(oracle, "surveil", 1, true) ~= nil
        then
            profile.cantripDig = 4
        elseif profile.draw > 0 then
            profile.cantripDig = 2
        end
    end

    return profile
end

function extractComboPairs(context)
    local pairs = {}
    local seen = {}

    for _, combo in ipairs(context.spellbookCombos or {}) do
        local uses = combo.uses
        if uses == nil and combo.combo ~= nil then
            uses = combo.combo.uses
        end
        uses = uses or {}

        local lowerNames = {}
        local displayNames = {}

        for _, use in ipairs(uses) do
            local name = nil

            if use.card ~= nil and use.card.name ~= nil then
                name = use.card.name
            elseif use.name ~= nil then
                name = use.name
            end

            if name ~= nil then
                table.insert(displayNames, name)
                table.insert(lowerNames, string.lower(name))
            end
        end

        if #lowerNames == 2 then
            local sortedNames = {lowerNames[1], lowerNames[2]}
            table.sort(sortedNames)

            local key = sortedNames[1] .. "|" .. sortedNames[2]

            if not seen[key] then
                seen[key] = true

                local cardA = findCardInMap(context.scryfallMap, sortedNames[1])
                local cardB = findCardInMap(context.scryfallMap, sortedNames[2])

                local produces = combo.produces
                if produces == nil and combo.combo ~= nil then
                    produces = combo.combo.produces
                end
                produces = produces or {}

                local infinite = false
                local productNames = {}

                for _, product in ipairs(produces) do
                    local productName = nil

                    if product.feature ~= nil and product.feature.name ~= nil then
                        productName = product.feature.name
                    elseif product.name ~= nil then
                        productName = product.name
                    end

                    if productName ~= nil then
                        table.insert(productNames, productName)

                        if
                            string.find(
                                string.lower(productName),
                                "infinite",
                                1,
                                true
                            ) ~= nil
                        then
                            infinite = true
                        end
                    end
                end

                local costA = cardA ~= nil and tonumber(cardA.cmc) or 3
                local costB = cardB ~= nil and tonumber(cardB.cmc) or 3

                local comboTag = combo.bracketTag
                if comboTag == nil and combo.combo ~= nil then
                    comboTag = combo.combo.bracketTag
                end

                table.insert(
                    pairs,
                    {
                        a = sortedNames[1],
                        b = sortedNames[2],
                        costA = costA,
                        costB = costB,
                        pairCmc = costA + costB,
                        cardNames = displayNames,
                        bracketTag = tostring(comboTag or ""),
                        definitelyTwoCard = true,
                        isTrulyInfinite = infinite,
                        products = productNames
                    }
                )
            end
        end
    end

    return pairs
end

function comboPieceHeld(name, hand, battlefield, commanderStates)
    for _, card in ipairs(hand) do
        if card.name == name then return true end
    end

    for _, card in ipairs(battlefield) do
        if card.name == name then return true end
    end

    for _, state in ipairs(commanderStates) do
        if state.cast and state.card.name == name then
            return true
        end
    end

    return false
end

function getWantedComboPieces(comboPairs, hand, battlefield, commanderStates)
    local wanted = {}

    for _, pair in ipairs(comboPairs) do
        if not comboPieceHeld(pair.a, hand, battlefield, commanderStates) then
            wanted[pair.a] = true
        end

        if not comboPieceHeld(pair.b, hand, battlefield, commanderStates) then
            wanted[pair.b] = true
        end
    end

    return wanted
end

function digForComboPiece(
    library,
    hand,
    battlefield,
    commanderStates,
    comboPairs,
    depth
)
    if #library == 0 then return end

    local wanted = getWantedComboPieces(
        comboPairs,
        hand,
        battlefield,
        commanderStates
    )

    local searchDepth = math.min(depth, #library)

    for i = 1, searchDepth do
        if wanted[library[i].name] then
            table.insert(hand, table.remove(library, i))
            return
        end
    end

    table.insert(hand, table.remove(library, 1))
end

local UINT32 = 4294967296

function imul32(a, b)
    a = a % UINT32
    b = b % UINT32

    local aLow = bit32.band(a, 65535)
    local aHigh = bit32.rshift(a, 16)
    local bLow = bit32.band(b, 65535)
    local bHigh = bit32.rshift(b, 16)

    return (
        aLow * bLow +
        (aHigh * bLow + aLow * bHigh) * 65536
    ) % UINT32
end

function seedFromString(str)
    local h = 5381
    for i = 1, #str do
        h = (h * 33 + string.byte(str, i)) % UINT32
    end
    return h
end

function makeRng(seed)
    local state = seed % UINT32

    return function()
        state = (state + 1831565813) % UINT32

        local t = bit32.bxor(state, bit32.rshift(state, 15))
        t = imul32(t, bit32.bor(1, state))

        local x = bit32.bxor(t, bit32.rshift(t, 7))
        local m = imul32(x, bit32.bor(61, t))

        t = bit32.bxor((t + m) % UINT32, t)

        local result = bit32.bxor(t, bit32.rshift(t, 14))

        return (result % UINT32) / UINT32
    end
end

function runGoldfishClock(context)
    local simCards = {}
    local listKey = string.lower(context.commanderName or "")

    if context.partnerName ~= nil then
        listKey = listKey .. "+" .. string.lower(context.partnerName)
    end

    for _, entry in ipairs(context.entries) do
        local card = findCardInMap(context.scryfallMap, entry.name)

        if card ~= nil then
            local profile = makeGoldfishProfile(card, entry.name)

            for i = 1, entry.count do
                table.insert(simCards, profile)
            end

            listKey =
                listKey ..
                "|" ..
                string.lower(entry.name) ..
                "x" ..
                tostring(entry.count)
        end
    end

    if #simCards < 50 then
        return nil
    end

    local commanderProfiles = {}

    local commanderCard = findCardInMap(
        context.scryfallMap,
        context.commanderName
    )

    if commanderCard ~= nil then
        table.insert(
            commanderProfiles,
            makeGoldfishProfile(
                commanderCard,
                context.commanderName
            )
        )
    end

    if context.partnerName ~= nil then
        local partnerCard = findCardInMap(
            context.scryfallMap,
            context.partnerName
        )

        if partnerCard ~= nil then
            table.insert(
                commanderProfiles,
                makeGoldfishProfile(
                    partnerCard,
                    context.partnerName
                )
            )
        end
    end

    local pairs = extractComboPairs(context)

    local result = simulateHands(
        simCards,
        commanderProfiles,
        pairs,
        SIMULATION_ITERATIONS,
        seedFromString(listKey)
    )

    result.comboPairs = pairs
    return result
end


function simulateHands(originalDeck, commanders, comboPairs, iterations, seed)
    local clocks = {}
    local comboClocks = {}
    local combatClocks = {}
    local commanderClocks = {}

    for iteration = 1, iterations do
        local rng = makeRng(seed + iteration - 1)

        local library = {}
        for i = 1, #originalDeck do
            library[i] = originalDeck[i]
        end

        shuffle(library, rng)

        local hand = {}
        for i = 1, 7 do
            table.insert(hand, table.remove(library, 1))
        end

        local openingLands = countLands(hand)

        if openingLands < 2 or openingLands > 5 then
            for _, card in ipairs(hand) do
                table.insert(library, card)
            end

            hand = {}
            shuffle(library, rng)

            for i = 1, 7 do
                table.insert(hand, table.remove(library, 1))
            end
        end

        local landsInPlay = 0
        local bonusLandMana = 0
        local permanentMana = 0

        local battlefield = {}
        local summoning = {}
        local commanderStates = {}

        for i, commander in ipairs(commanders) do
            commanderStates[i] = {
                card = commander,
                cast = false,
                summoning = false,
                damage = 0
            }
        end

        local totalCombatDamage = 0
        local comboTurn = nil
        local combatTurn = nil
        local commanderTurn = nil

        for turn = 1, 15 do
            for _, card in ipairs(summoning) do
                table.insert(battlefield, card)
            end

            summoning = {}

            for _, state in ipairs(commanderStates) do
                if state.summoning then
                    state.summoning = false
                end
            end

            if #library > 0 then
                table.insert(hand, table.remove(library, 1))
            end

            local landIndex = nil
            for i, card in ipairs(hand) do
                if card.land then
                    landIndex = i
                    break
                end
            end

            if landIndex ~= nil then
                local land = table.remove(hand, landIndex)

                landsInPlay = landsInPlay + 1

                bonusLandMana =
                    bonusLandMana +
                    math.max(
                        0,
                        (land.landMana or 1) - 1
                    )
            end

            local mana =
                landsInPlay +
                bonusLandMana +
                permanentMana

            for _, card in ipairs(battlefield) do
                if card.manaNext ~= nil then
                    mana = mana + card.manaNext
                end
            end

            if
                checkComboAvailable(
                    comboPairs,
                    hand,
                    battlefield,
                    commanderStates,
                    mana
                )
            then
                comboTurn = turn
                break
            end

            local didSomething = true

            -- Burst mana
            while didSomething do
                didSomething = false

                for i, card in ipairs(hand) do
                    if card.burstMana > 0 and card.cmc <= mana then
                        mana = mana - card.cmc + card.burstMana
                        table.remove(hand, i)
                        didSomething = true
                        break
                    end
                end
            end

            -- Rocks / dorks
            didSomething = true

            while didSomething do
                didSomething = false

                for i, card in ipairs(hand) do
                    if card.rockMana > 0 and card.cmc <= mana then
                        mana = mana - card.cmc
                        table.remove(hand, i)

                        if card.creature then
                            table.insert(
                                summoning,
                                {
                                    name = card.name,
                                    creature = true,
                                    power = card.power,
                                    manaNext = card.rockMana
                                }
                            )
                        else
                            permanentMana = permanentMana + card.rockMana
                            mana = mana + card.rockMana
                        end

                        didSomething = true
                        break
                    end
                end
            end

            -- Land ramp
            didSomething = true

            while didSomething do
                didSomething = false

                for i, card in ipairs(hand) do
                    if card.landRamp and card.cmc <= mana then
                        mana = mana - card.cmc
                        table.remove(hand, i)
                        landsInPlay = landsInPlay + 1
                        didSomething = true
                        break
                    end
                end
            end

            -- Tutors
            didSomething = true

            while didSomething do
                didSomething = false

                for i, card in ipairs(hand) do
                    if card.tutor and card.cmc <= mana then
                        mana = mana - card.cmc
                        table.remove(hand, i)

                        tutorBestCard(
                            library,
                            hand,
                            battlefield,
                            commanderStates,
                            comboPairs
                        )

                        didSomething = true
                        break
                    end
                end
            end

            -- Cheap dig
            didSomething = true

            while didSomething do
                didSomething = false

                for i, card in ipairs(hand) do
                    if
                        card.cantripDig ~= nil
                        and card.cantripDig > 0
                        and card.cmc <= mana
                    then
                        mana = mana - card.cmc
                        local depth = card.cantripDig
                        table.remove(hand, i)

                        digForComboPiece(
                            library,
                            hand,
                            battlefield,
                            commanderStates,
                            comboPairs,
                            depth
                        )

                        didSomething = true
                        break
                    end
                end
            end

            -- Normal draw
            didSomething = true

            while didSomething do
                didSomething = false

                for i, card in ipairs(hand) do
                    if
                        card.draw > 0
                        and (card.cantripDig == nil or card.cantripDig == 0)
                        and card.cmc <= mana
                    then
                        mana = mana - card.cmc
                        local drawCount = card.draw
                        table.remove(hand, i)

                        for d = 1, drawCount do
                            if #library > 0 then
                                table.insert(hand, table.remove(library, 1))
                            end
                        end

                        didSomething = true
                        break
                    end
                end
            end

            -- Commander(s)
            for _, state in ipairs(commanderStates) do
                if not state.cast and state.card.cmc <= mana then
                    mana = mana - state.card.cmc
                    state.cast = true
                    state.summoning = true
                end
            end

            -- Creatures
            while true do
                local bestIndex = nil
                local bestCost = 999

                for i, card in ipairs(hand) do
                    if
                        card.creature
                        and card.cmc <= mana
                        and card.cmc < bestCost
                    then
                        bestIndex = i
                        bestCost = card.cmc
                    end
                end

                if bestIndex == nil then
                    break
                end

                local creature = table.remove(hand, bestIndex)
                mana = mana - creature.cmc
                table.insert(summoning, creature)
            end

            local thisCombat = 0
            for _, creature in ipairs(battlefield) do
                thisCombat = thisCombat + (creature.power or 0)
            end

            totalCombatDamage = totalCombatDamage + thisCombat

            if combatTurn == nil and totalCombatDamage >= 40 then
                combatTurn = turn
            end

            for _, state in ipairs(commanderStates) do
                if state.cast and not state.summoning then
                    state.damage = state.damage + (state.card.power or 0)

                    if commanderTurn == nil and state.damage >= 21 then
                        commanderTurn = turn
                    end
                end
            end
        end

        if comboTurn ~= nil then
            table.insert(comboClocks, comboTurn)
        end

        if combatTurn ~= nil then
            table.insert(combatClocks, combatTurn)
        end

        if commanderTurn ~= nil then
            table.insert(commanderClocks, commanderTurn)
        end

        local best = 16

        if comboTurn ~= nil and comboTurn < best then
            best = comboTurn
        end

        if combatTurn ~= nil and combatTurn < best then
            best = combatTurn
        end

        if commanderTurn ~= nil and commanderTurn < best then
            best = commanderTurn
        end

        table.insert(clocks, best)
    end

    local noWin = 0
    for _, value in ipairs(clocks) do
        if value == 16 then
            noWin = noWin + 1
        end
    end

    return {
        ok = true,
        iters = iterations,
        p5 = quantile(clocks, 0.05),
        median = quantile(clocks, 0.50),

        noWinPct = math.floor(
            (noWin / iterations) * 100 + 0.5
        ),

        comboMedian = quantile(comboClocks, 0.50),

        comboRate = math.floor(
            (#comboClocks / iterations) * 100 + 0.5
        ),

        combatMedian = quantile(combatClocks, 0.50),
        commanderMedian = quantile(commanderClocks, 0.50),

        meaningful =
            (noWin / iterations) < 0.50
    }
end

function checkComboAvailable(pairs, hand, battlefield, commanderStates, mana)
    if #pairs == 0 then
        return false
    end

    local available = {}

    for _, card in ipairs(hand) do
        available[card.name] = true
    end

    for _, card in ipairs(battlefield) do
        available[card.name] = true
    end

    for _, state in ipairs(commanderStates) do
        if state.cast then
            available[state.card.name] = true
        end
    end

    for _, pair in ipairs(pairs) do
        if available[pair.a] and available[pair.b] then
            local need = 0

            if not isOnBoard(pair.a, battlefield, commanderStates) then
                need = need + pair.costA
            end

            if not isOnBoard(pair.b, battlefield, commanderStates) then
                need = need + pair.costB
            end

            if mana >= need then
                return true
            end
        end
    end

    return false
end

function isOnBoard(name, battlefield, commanderStates)
    for _, card in ipairs(battlefield) do
        if card.name == name then
            return true
        end
    end

    for _, state in ipairs(commanderStates) do
        if state.cast and state.card.name == name then
            return true
        end
    end

    return false
end

function tutorBestCard(library, hand, battlefield, commanderStates, pairs)
    local held = {}

    for _, card in ipairs(hand) do
        held[card.name] = true
    end

    for _, card in ipairs(battlefield) do
        held[card.name] = true
    end

    for _, state in ipairs(commanderStates) do
        if state.cast then
            held[state.card.name] = true
        end
    end

    for _, pair in ipairs(pairs) do
        if held[pair.a] and not held[pair.b] then
            if moveNamedCard(library, hand, pair.b) then
                return
            end
        end

        if held[pair.b] and not held[pair.a] then
            if moveNamedCard(library, hand, pair.a) then
                return
            end
        end
    end

    local bestIndex = nil
    local bestPower = -1

    for i, card in ipairs(library) do
        if card.creature and card.power > bestPower then
            bestPower = card.power
            bestIndex = i
        end
    end

    if bestIndex ~= nil then
        table.insert(hand, table.remove(library, bestIndex))
    end
end

function moveNamedCard(library, hand, name)
    for i, card in ipairs(library) do
        if card.name == name then
            table.insert(hand, table.remove(library, i))
            return true
        end
    end

    return false
end

function buildBracketAnalysis(context, clock)
    local counts = {
        fastMana = 0,
        ramp = 0,
        tutors = 0,
        interaction = 0,
        cardAdvantage = 0
    }

    local gameChangerNames = {}
    local gameChangerSeen = {}

    local cmcTotal = 0
    local cmcCount = 0
    local landCount = 0

    for _, entry in ipairs(context.entries) do
        local card = findCardInMap(context.scryfallMap, entry.name)

        if card ~= nil then
            local typeLine = string.lower(card.type_line or "")

            local isLand =
                string.find(typeLine, "land", 1, true) ~= nil
                and string.find(typeLine, "//", 1, true) == nil

            if card.game_changer == true then
                local gcName =
                    card.original_name
                    or card.name
                    or entry.name

                local gcKey = string.lower(gcName)

                if not gameChangerSeen[gcKey] then
                    gameChangerSeen[gcKey] = true
                    table.insert(gameChangerNames, gcName)
                end
            end

            if isLand then
                landCount = landCount + entry.count
            else
                cmcTotal =
                    cmcTotal +
                    ((tonumber(card.cmc) or 0) * entry.count)

                cmcCount = cmcCount + entry.count
            end

            if not isLand then
                local profile = makeGoldfishProfile(card, entry.name)

                if profile.tutor then
                    counts.tutors = counts.tutors + entry.count
                end

                if profile.landRamp then
                    counts.ramp = counts.ramp + entry.count
                end

                if profile.rockMana > 0 or profile.burstMana > 0 then
                    counts.ramp = counts.ramp + entry.count
                end

                if
                    profile.burstMana > 0
                    or (
                        profile.rockMana > 0
                        and profile.cmc <= 2
                    )
                then
                    counts.fastMana = counts.fastMana + entry.count
                end

                if profile.interaction then
                    counts.interaction = counts.interaction + entry.count
                end

                if profile.draw > 0 then
                    counts.cardAdvantage = counts.cardAdvantage + entry.count
                end
            end
        end
    end

    local avgCmc =
        cmcCount > 0
        and (cmcTotal / cmcCount)
        or 3

    local comboPairs =
        clock.comboPairs
        or extractComboPairs(context)

    local twoCardDetails = {}
    local significantComboCount = 0

    for _, pair in ipairs(comboPairs) do
        if pair.isTrulyInfinite then
            table.insert(twoCardDetails, pair)
            significantComboCount = significantComboCount + 1
        end
    end

    local spellbookTag = nil

    if
        context.spellbookEstimate ~= nil
        and context.spellbookEstimate.bracketTag ~= nil
    then
        spellbookTag = tostring(context.spellbookEstimate.bracketTag)
    end

    return {
        counts = counts,
        avgCmc = avgCmc,
        landCount = landCount,
        gameChangerCount = #gameChangerNames,
        gameChangerNames = gameChangerNames,
        comboCount = #context.spellbookCombos,
        significantComboCount = significantComboCount,
        hasTwoCardCombo = #twoCardDetails > 0,
        twoCardComboDetails = twoCardDetails,
        spellbookTag = spellbookTag,
        goldfishClock = clock
    }
end

function scoreFastMana(count)
    if count == 0 then return 0 end
    if count <= 2 then return 4 end
    if count <= 5 then return 8 end
    if count <= 8 then return 12 end
    return 15
end

function scoreTutors(count)
    if count == 0 then return 0 end
    if count <= 2 then return 4 end
    if count <= 5 then return 8 end
    if count <= 8 then return 12 end
    return 15
end

function scoreInteraction(count)
    if count == 0 then return 0 end
    if count <= 3 then return 2 end
    if count <= 6 then return 5 end
    if count <= 10 then return 8 end
    return 10
end

function scoreCardAdvantage(count)
    if count == 0 then return 0 end
    if count <= 2 then return 3 end
    if count <= 5 then return 6 end
    if count <= 8 then return 8 end
    return 10
end

function scoreComboCount(combos)
    if combos == nil then
        return 0
    end

    if type(combos) == "number" then
        if combos == 0 then return 0 end
        if combos <= 2 then return 5 end
        if combos <= 5 then return 10 end
        return 15
    end

    if #combos == 0 then
        return 0
    end

    local weighted = 0

    for _, combo in ipairs(combos) do
        local cmc = combo.pairCmc
        local weight

        if cmc == nil then
            weight = 0.7
        elseif cmc <= 4 then
            weight = 1
        elseif cmc <= 6 then
            weight = 0.7
        else
            weight = 0.4
        end

        weighted = weighted + weight
    end

    if weighted < 0.5 then return 0 end
    if weighted <= 2 then return 5 end
    if weighted <= 5 then return 10 end
    return 15
end

function scoreCmc(avgCmc)
    if avgCmc < 2 then return 10 end
    if avgCmc < 2.5 then return 8 end
    if avgCmc < 3 then return 5 end
    if avgCmc < 3.5 then return 3 end
    return 0
end

function getBracketInfo(num)
    local brackets = {
        [1] = {num = 1, name = "Exhibition"},
        [2] = {num = 2, name = "Core"},
        [3] = {num = 3, name = "Upgraded"},
        [4] = {num = 4, name = "Optimized"},
        [5] = {num = 5, name = "cEDH"}
    }

    num = math.max(1, math.min(5, num))
    return brackets[num]
end

function determineBracketCore(analysis)
    local floor = 1
    local floorReasons = {}
    local speedGatedInfiniteCount = 0

    if analysis.gameChangerCount > 0 then
        if analysis.gameChangerCount >= 4 then
            floor = math.max(floor, 4)
            table.insert(
                floorReasons,
                tostring(analysis.gameChangerCount) ..
                " Game Changers - Bracket 4 floor"
            )
        else
            floor = math.max(floor, 3)
            table.insert(
                floorReasons,
                tostring(analysis.gameChangerCount) ..
                " Game Changer" ..
                (analysis.gameChangerCount > 1 and "s" or "") ..
                " - Bracket 3 floor"
            )
        end
    end

    if analysis.hasTwoCardCombo then
        local comboFloor = 1

        for _, combo in ipairs(analysis.twoCardComboDetails) do
            local df = 1

            if combo.isTrulyInfinite and combo.definitelyTwoCard then
                local comboTurn = analysis.goldfishClock.comboMedian
                local comboRate = analysis.goldfishClock.comboRate or 0

                local accelerated =
                    analysis.counts.fastMana >= 2
                    or analysis.counts.tutors >= 3

                local fastEnough = false

                if comboTurn ~= nil then
                    if comboTurn <= 6 and accelerated then
                        fastEnough = true
                    elseif comboTurn == 7 and comboRate >= 70 then
                        fastEnough = true
                    end
                end

                local tag = string.upper(combo.bracketTag or "")

                if comboTurn ~= nil and not fastEnough then
                    df = 3
                    speedGatedInfiniteCount = speedGatedInfiniteCount + 1
                elseif tag == "R" or tag == "S" then
                    df = 4
                else
                    df = 3
                end
            end

            comboFloor = math.max(comboFloor, df)
        end

        if comboFloor >= 4 then
            floor = math.max(floor, 4)
            table.insert(
                floorReasons,
                "Two-card infinite combo - Bracket 4 floor"
            )
        elseif comboFloor >= 3 then
            floor = math.max(floor, 3)
            table.insert(
                floorReasons,
                "Two-card infinite combo - Bracket 3 floor"
            )
        end
    end

    local comboArg = analysis.twoCardComboDetails

    local softScore =
        scoreFastMana(analysis.counts.fastMana)
        + scoreTutors(analysis.counts.tutors)
        + scoreInteraction(analysis.counts.interaction)
        + scoreCardAdvantage(analysis.counts.cardAdvantage)
        + scoreComboCount(comboArg)
        + scoreCmc(analysis.avgCmc)

    local modifiedSoftScore =
        math.min(
            75,
            roundNumber(softScore)
        )

    local softBracket

    if modifiedSoftScore <= 15 then
        softBracket = 1
    elseif modifiedSoftScore <= 30 then
        softBracket = 2
    elseif modifiedSoftScore <= 50 then
        softBracket = 3
    else
        softBracket = 4
    end

    if
        softBracket >= 3
        and floor < 3
        and analysis.gameChangerCount == 0
        and analysis.significantComboCount < 3
    then
        softBracket = 2
    end

    local spellbookBracket = nil

    if analysis.spellbookTag ~= nil then
        local tagMap = {
            E = 1,
            C = 2,
            O = 3,
            P = 3,
            S = 4,
            R = 4
        }

        spellbookBracket =
            tagMap[string.upper(analysis.spellbookTag)]

        if spellbookBracket ~= nil and spellbookBracket >= 4 then
            local localB4Signal =
                floor >= 4
                or modifiedSoftScore > 50

            if not localB4Signal then
                spellbookBracket = 3
            end
        end

        if
            spellbookBracket ~= nil
            and spellbookBracket >= 3
            and floor < 3
            and analysis.gameChangerCount == 0
            and analysis.significantComboCount < 3
        then
            spellbookBracket = 2
        end
    end

    local combined = softBracket

    if spellbookBracket ~= nil then
        combined = math.max(combined, spellbookBracket)
    end

    local finalBracket = math.max(floor, combined)

    local tempoTooSlow =
        analysis.goldfishClock ~= nil
        and analysis.goldfishClock.meaningful
        and analysis.goldfishClock.median ~= nil
        and analysis.goldfishClock.median >= 7

    if
        modifiedSoftScore >= 60
        and floor >= 4
        and analysis.comboCount >= 3
    then
        finalBracket = 5
    elseif
        modifiedSoftScore >= 55
        and floor >= 4
        and analysis.comboCount >= 2
        and analysis.counts.fastMana >= 6
        and not tempoTooSlow
    then
        finalBracket = 5
    elseif
        analysis.gameChangerCount >= 10
        and (
            (
                modifiedSoftScore >= 55
                and analysis.comboCount >= 3
            )
            or (
                (
                    analysis.spellbookTag == "S"
                    or analysis.spellbookTag == "R"
                )
                and analysis.counts.fastMana >= 6
                and not tempoTooSlow
            )
        )
    then
        finalBracket = 5
    end

    local borderline = nil

    if finalBracket == 3 and speedGatedInfiniteCount > 0 then
        borderline = {
            toward = 4,
            type = "late-combo-B3/B4",
            reason =
                "two-card infinite combo assembles around turn " ..
                tostring(analysis.goldfishClock.comboMedian or "?") ..
                " in " ..
                tostring(analysis.goldfishClock.comboRate or 0) ..
                "% of hands"
        }
    end

    local powerStrength = pwStrength(
        analysis,
        finalBracket,
        floor,
        floor,
        modifiedSoftScore
    )

    local powerSeverity = pwSeverity(
        analysis,
        finalBracket
    )

    powerStrength =
        math.max(
            finalBracket,
            math.min(
                finalBracket + 0.95,
                powerStrength
            )
        )

    local powerLevel =
        roundToTenth(
            math.min(
                10,
                math.max(
                    1,
                    pwToPower(powerStrength)
                )
            )
        )

    local powerCI = calculatePowerCI(
        analysis,
        comboArg,
        powerLevel
    )

    return {
        bracket = getBracketInfo(finalBracket),
        floor = floor,
        softBracket = softBracket,
        spellbookBracket = spellbookBracket,
        softScore = softScore,
        modifiedSoftScore = modifiedSoftScore,
        borderline = borderline,
        floorReasons = floorReasons,
        powerLevel = powerLevel,
        powerCI = powerCI,
        powerStrength = powerStrength,
        powerSeverity = powerSeverity,
        speedGatedInfiniteCount = speedGatedInfiniteCount
    }
end

function pwSoftCont(modifiedSoftScore)
    local m = modifiedSoftScore or 0

    if m <= 15 then
        return 1 + 0.95 * m / 15
    end

    if m <= 30 then
        return 2 + 0.95 * (m - 15) / 15
    end

    if m <= 50 then
        return 3 + 0.95 * (m - 30) / 20
    end

    return 4 + math.min(0.95, 0.95 * (m - 50) / 25)
end

function pwSeverity(analysis, band)
    local values = {}
    local counts = analysis.counts or {}
    local clock = analysis.goldfishClock
    local gc = analysis.gameChangerCount or 0

    if gc > 0 then
        if band <= 3 then
            table.insert(values, math.min(1, gc / 3))
        else
            table.insert(
                values,
                math.min(
                    1,
                    math.max(
                        0,
                        (gc - 4) / 8
                    )
                )
            )
        end
    end

    if clock ~= nil and clock.ok then
        if
            clock.comboMedian ~= nil
            and (clock.comboRate or 0) > 0
        then
            table.insert(
                values,
                clamp01((11 - clock.comboMedian) / 7)
                *
                math.min(1, (clock.comboRate or 0) / 100)
            )
        end

        if clock.meaningful and clock.median ~= nil then
            table.insert(
                values,
                clamp01((11 - clock.median) / 7)
            )
        end
    end

    if (counts.fastMana or 0) >= 4 then
        table.insert(
            values,
            math.min(1, (counts.fastMana - 3) / 7)
        )
    end

    if (counts.tutors or 0) >= 6 then
        table.insert(
            values,
            math.min(1, (counts.tutors - 5) / 8)
        )
    end

    if #values == 0 then
        return 0
    end

    local best = 0
    for _, value in ipairs(values) do
        if value > best then
            best = value
        end
    end

    return clamp01(best)
end

function pwStrength(
    analysis,
    finalBracket,
    floor,
    legalFloor,
    modifiedSoftScore
)
    local softContinuous = pwSoftCont(modifiedSoftScore)
    local best = softContinuous
    local softBand = math.floor(softContinuous)

    local softPlus =
        softContinuous
        +
        0.95
        *
        pwSeverity(analysis, softBand)
        *
        (
            softBand
            + 0.95
            - softContinuous
        )

    if softPlus > best then
        best = softPlus
    end

    local candidates = {floor, legalFloor, finalBracket}

    for _, bracket in ipairs(candidates) do
        if bracket > 1 then
            local value =
                bracket
                +
                0.95
                *
                pwSeverity(analysis, bracket)

            if value > best then
                best = value
            end
        end
    end

    return best
end

function pwToPower(strength)
    local anchors = {
        {1.00, 1.0},
        {2.00, 3.0},
        {3.00, 5.0},
        {4.00, 7.0},
        {5.00, 9.0},
        {5.95, 10.0}
    }

    local value = math.max(1, math.min(5.95, strength))

    for i = 2, #anchors do
        local x0 = anchors[i - 1][1]
        local y0 = anchors[i - 1][2]
        local x1 = anchors[i][1]
        local y1 = anchors[i][2]

        if value <= x1 then
            return
                y0
                +
                (y1 - y0)
                *
                (value - x0)
                /
                (x1 - x0)
        end
    end

    return 10
end

function calculatePowerCI(analysis, comboArg, powerLevel)
    local components = {
        scoreFastMana(analysis.counts.fastMana),
        scoreTutors(analysis.counts.tutors),
        scoreInteraction(analysis.counts.interaction),
        scoreCardAdvantage(analysis.counts.cardAdvantage),
        scoreComboCount(comboArg),
        scoreCmc(analysis.avgCmc)
    }

    local mean = 0

    for _, value in ipairs(components) do
        mean = mean + value
    end

    mean = mean / #components

    local variance = 0

    for _, value in ipairs(components) do
        variance =
            variance +
            (value - mean) * (value - mean)
    end

    variance = variance / #components

    local stdDev = math.sqrt(variance)
    local fromVariance = math.min(0.4, stdDev * 0.06)

    local boundaries = {3,5,7,9}
    local minDistance = math.huge

    for _, boundary in ipairs(boundaries) do
        local distance = math.abs(powerLevel - boundary)

        if distance < minDistance then
            minDistance = distance
        end
    end

    local fromBoundary =
        math.max(
            0.1,
            0.5 - minDistance * 0.25
        )

    return roundToTenth(
        math.max(
            0.2,
            math.min(
                1.2,
                fromVariance + fromBoundary
            )
        )
    )
end


function buildWhyBracket(context, analysis, result)
    local lines = {}
    local clock = analysis.goldfishClock or {}
    local primaryCombo = nil

    if
        analysis.twoCardComboDetails ~= nil
        and #analysis.twoCardComboDetails > 0
    then
        primaryCombo = analysis.twoCardComboDetails[1]
    end

    if primaryCombo ~= nil then
        local comboName = comboDisplayName(primaryCombo)

        local tag = string.upper(
            primaryCombo.bracketTag
            or analysis.spellbookTag
            or ""
        )

        if tag == "R" or tag == "S" then
            table.insert(
                lines,
                "Two-card infinite combo: " ..
                comboName ..
                " - Commander Spellbook rates it top-tier power"
            )
        else
            table.insert(
                lines,
                "Two-card infinite combo: " ..
                comboName ..
                " - establishes a Bracket 3-or-higher floor"
            )
        end
    end

    if analysis.gameChangerCount > 0 then
        local text =
            tostring(analysis.gameChangerCount) ..
            " Game Changer" ..
            (analysis.gameChangerCount == 1 and "" or "s")

        if analysis.gameChangerCount >= 4 then
            text =
                text ..
                " - more than Bracket 3 allows, forcing Bracket 4"
        else
            text =
                text ..
                " - establishes at least a Bracket 3 floor"
        end

        table.insert(lines, text)
    end

    if
        result.borderline ~= nil
        and result.borderline.type == "late-combo-B3/B4"
    then
        local comboName =
            primaryCombo ~= nil
            and comboDisplayName(primaryCombo)
            or "the detected infinite combo"

        table.insert(
            lines,
            "Borderline verdict - close to B4: contains a two-card infinite combo (" ..
            comboName ..
            ") that assembles around turn " ..
            tostring(clock.comboMedian or "?") ..
            " in " ..
            tostring(clock.comboRate or 0) ..
            "% of hands - the late assembly keeps it in Bracket 3, but pods vary on late combos"
        )
    end

    if
        result.modifiedSoftScore >= 45
        or (
            result.softBracket ~= nil
            and result.softBracket > result.floor
        )
    then
        table.insert(
            lines,
            "High optimization - score " ..
            tostring(result.modifiedSoftScore) ..
            "/75 (" ..
            tostring(analysis.counts.tutors) ..
            " tutors, " ..
            tostring(analysis.counts.interaction) ..
            " interaction spells, " ..
            tostring(analysis.counts.cardAdvantage) ..
            " card-advantage sources, avg MV " ..
            string.format("%.2f", analysis.avgCmc) ..
            ") - raises the deck above its hard floor"
        )
    end

    if #lines == 0 then
        local bracket = result.bracket.num

        if bracket == 1 then
            table.insert(
                lines,
                "B1 Exhibition: no hard-floor signals and very low optimization; this build is primarily theme-driven rather than efficiency-driven"
            )
        elseif bracket == 2 then
            table.insert(
                lines,
                "B2 Core: no dedicated hard-floor combo or Game Changer signal; optimization score " ..
                tostring(result.modifiedSoftScore) ..
                "/75"
            )
        elseif bracket == 3 then
            table.insert(
                lines,
                "B3 Upgraded: tuned construction and measured speed place the deck above Core without a Bracket 4 hard-floor signal"
            )
        elseif bracket == 4 then
            table.insert(
                lines,
                "B4 Optimized: high-power construction and hard-floor signals push this build beyond Bracket 3 restrictions"
            )
        else
            table.insert(
                lines,
                "B5 cEDH: the deck combines high optimization, fast mana, efficient interaction, and competitive win conditions"
            )
        end
    end

    return lines
end

function buildDetected(context, analysis, result)
    local lines = {}

    table.insert(
        lines,
        tostring(analysis.comboCount) ..
        " combo" ..
        (analysis.comboCount == 1 and "" or "s")
    )

    table.insert(
        lines,
        tostring(analysis.gameChangerCount) ..
        " Game Changer" ..
        (analysis.gameChangerCount == 1 and "" or "s")
    )

    if analysis.twoCardComboDetails ~= nil then
        for i = 1, math.min(5, #analysis.twoCardComboDetails) do
            local combo = analysis.twoCardComboDetails[i]
            local suffix = combo.isTrulyInfinite and " [infinite]" or ""

            table.insert(
                lines,
                comboDisplayName(combo) .. suffix
            )
        end
    end

    if analysis.gameChangerNames ~= nil then
        for i = 1, math.min(5, #analysis.gameChangerNames) do
            table.insert(
                lines,
                "Game Changer: " ..
                analysis.gameChangerNames[i]
            )
        end
    end

    return lines
end

function createPanelText(label, z, fontSize, color, tooltip)
    self.createButton({
        click_function = "noop",
        function_owner = self,
        label = label,
        position = {0, TEXT_HEIGHT, z},
        rotation = {0,0,0},
        width = 0,
        height = 0,
        font_size = fontSize,
        scale = TEXT_SCALE,
        font_color = color or COLOR_BLACK,
        tooltip = tooltip or ""
    })
end

function buildBoardWhyText(analysis, result)
    local lines = {}

    if
        analysis.twoCardComboDetails ~= nil
        and #analysis.twoCardComboDetails > 0
    then
        table.insert(
            lines,
            "2-card infinite: " ..
            comboDisplayName(
                analysis.twoCardComboDetails[1]
            )
        )
    end

    if analysis.gameChangerCount > 0 then
        table.insert(
            lines,
            tostring(analysis.gameChangerCount) ..
            " Game Changer" ..
            (analysis.gameChangerCount == 1 and "" or "s") ..
            (
                analysis.gameChangerCount >= 4
                and " - B4 floor"
                or " - B3 floor"
            )
        )
    end

    if result.borderline ~= nil then
        table.insert(
            lines,
            "Borderline B" ..
            tostring(result.borderline.toward) ..
            ": combo T" ..
            tostring(analysis.goldfishClock.comboMedian or "?") ..
            " in " ..
            tostring(analysis.goldfishClock.comboRate or 0) ..
            "% of hands"
        )
    end

    if #lines == 0 then
        table.insert(
            lines,
            "Optimization " ..
            tostring(result.modifiedSoftScore) ..
            "/75 | Fast mana " ..
            tostring(analysis.counts.fastMana) ..
            " | Tutors " ..
            tostring(analysis.counts.tutors)
        )
    elseif #lines < 2 and result.modifiedSoftScore >= 45 then
        table.insert(
            lines,
            "Optimization " ..
            tostring(result.modifiedSoftScore) ..
            "/75 | Fast mana " ..
            tostring(analysis.counts.fastMana) ..
            " | Tutors " ..
            tostring(analysis.counts.tutors)
        )
    end

    while #lines > 2 do
        table.remove(lines)
    end

    return table.concat(lines, "\n")
end

function buildBoardDetectedText(analysis)
    local firstLine =
        tostring(analysis.comboCount) ..
        " combo" ..
        (analysis.comboCount == 1 and "" or "s") ..
        "  |  " ..
        tostring(analysis.gameChangerCount) ..
        " Game Changer" ..
        (analysis.gameChangerCount == 1 and "" or "s")

    local secondLine = nil

    if
        analysis.twoCardComboDetails ~= nil
        and #analysis.twoCardComboDetails > 0
    then
        secondLine =
            comboDisplayName(
                analysis.twoCardComboDetails[1]
            ) ..
            " [infinite]"

    elseif
        analysis.gameChangerNames ~= nil
        and #analysis.gameChangerNames > 0
    then
        local shown = {}

        for i = 1, math.min(3, #analysis.gameChangerNames) do
            table.insert(shown, analysis.gameChangerNames[i])
        end

        secondLine = table.concat(shown, ", ")

        if #analysis.gameChangerNames > 3 then
            secondLine = secondLine .. ", ..."
        end
    end

    if secondLine ~= nil then
        return firstLine .. "\n" .. secondLine
    end

    return firstLine
end

function buildBoardClockText(clock)
    local firstLine =
        "Typical T" ..
        tostring(clock.median or "?") ..
        "  |  Fastest 5% T" ..
        tostring(clock.p5 or "?")

    if clock.comboMedian ~= nil then
        return
            firstLine ..
            "\nCombo T" ..
            tostring(clock.comboMedian) ..
            " in " ..
            tostring(clock.comboRate or 0) ..
            "%"
    end

    return firstLine
end

function renderResultPanel(context, analysis, result)
    createCommonInterface()

    local info = result.bracket
    local clock = analysis.goldfishClock or {}

    local commanderText = context.commanderName

    if context.partnerName ~= nil then
        commanderText =
            context.commanderName ..
            " + " ..
            context.partnerName
    end

    local tooltip = buildResultTooltip(
        context,
        analysis,
        result
    )

    self.createButton({
        click_function = "noop",
        function_owner = self,
        label = "",
        position = RESULT_POSITION,
        rotation = {0,0,0},
        width = 3550,
        height = 1750,
        font_size = 1,
        scale = PANEL_SCALE,
        color = COLOR_PANEL,
        hover_color = COLOR_PANEL,
        press_color = COLOR_PANEL,
        tooltip = tooltip
    })

    createPanelText(
        "B" ..
        tostring(info.num) ..
        " - " ..
        string.upper(info.name) ..
        "     POWER " ..
        string.format("%.1f", result.powerLevel) ..
        "/10",
        -0.04,
        145,
        COLOR_DARK_PURPLE,
        tooltip
    )

    createPanelText(
        commanderText,
        0.06,
        105,
        COLOR_DARK_GRAY,
        tooltip
    )

    local whyHeadingZ = 0.18
    local whyBodyZ = 0.27
    local detectedHeadingZ = 0.40
    local detectedBodyZ = 0.48
    local clockHeadingZ = 0.58
    local clockBodyZ = 0.66

    if context.companionName ~= nil then
        createPanelText(
            "Companion: " ..
            context.companionName,
            0.14,
            82,
            COLOR_DARK_GRAY,
            tooltip
        )

        whyHeadingZ = 0.22
        whyBodyZ = 0.31
        detectedHeadingZ = 0.43
        detectedBodyZ = 0.50
        clockHeadingZ = 0.60
        clockBodyZ = 0.68
    end

    createPanelText(
        "WHY THIS BRACKET",
        whyHeadingZ,
        112,
        COLOR_DARK_PURPLE,
        tooltip
    )

    createPanelText(
        buildBoardWhyText(analysis, result),
        whyBodyZ,
        88,
        COLOR_BLACK,
        tooltip
    )

    createPanelText(
        "DETECTED",
        detectedHeadingZ,
        112,
        COLOR_DARK_PURPLE,
        tooltip
    )

    createPanelText(
        buildBoardDetectedText(analysis),
        detectedBodyZ,
        85,
        COLOR_BLACK,
        tooltip
    )

    createPanelText(
        "MODELLED CLOCK",
        clockHeadingZ,
        112,
        COLOR_DARK_PURPLE,
        tooltip
    )

    createPanelText(
        buildBoardClockText(clock),
        clockBodyZ,
        82,
        COLOR_BLACK,
        tooltip
    )

    local description =
        "ScrollVault Commander Analyzer\n" ..
        "B" ..
        tostring(info.num) ..
        " - " ..
        info.name ..
        "\nPower " ..
        string.format("%.1f", result.powerLevel) ..
        "/10\nCommander: " ..
        commanderText ..
        "\nLibrary: " ..
        tostring(context.libraryCount or "?") ..
        " cards\nCommander deck total: " ..
        tostring(context.totalDeckCount or "?") ..
        " cards"

    if context.companionName ~= nil then
        description =
            description ..
            "\nCompanion: " ..
            context.companionName
    end

    self.setDescription(description)
end

function buildResultTooltip(context, analysis, result)
    local lines = {}

    table.insert(lines, "ScrollVault Commander Analyzer")
    table.insert(lines, "")

    table.insert(
        lines,
        "B" ..
        tostring(result.bracket.num) ..
        " - " ..
        result.bracket.name ..
        " | Power " ..
        string.format("%.1f", result.powerLevel) ..
        "/10"
    )

    table.insert(lines, "Commander: " .. context.commanderName)

    if context.partnerName ~= nil then
        table.insert(lines, "Partner: " .. context.partnerName)
    end

    if context.companionName ~= nil then
        table.insert(lines, "Companion: " .. context.companionName)
    end

    table.insert(
        lines,
        "Library: " ..
        tostring(context.libraryCount or "?") ..
        " cards"
    )

    table.insert(
        lines,
        "Commander deck total: " ..
        tostring(context.totalDeckCount or "?") ..
        " cards"
    )

    table.insert(lines, "")
    table.insert(lines, "WHY THIS BRACKET")

    for _, line in ipairs(result.whyLines or {}) do
        table.insert(lines, "- " .. line)
    end

    table.insert(lines, "")
    table.insert(lines, "DETECTED")

    for _, line in ipairs(result.detectedLines or {}) do
        table.insert(lines, "- " .. line)
    end

    table.insert(lines, "")
    table.insert(lines, "MODELLED CLOCK")

    local clock = analysis.goldfishClock or {}

    table.insert(
        lines,
        "Typical: T" ..
        tostring(clock.median or "?")
    )

    table.insert(
        lines,
        "Fastest 5%: T" ..
        tostring(clock.p5 or "?")
    )

    if clock.comboMedian ~= nil then
        table.insert(
            lines,
            "Combo: T" ..
            tostring(clock.comboMedian) ..
            " in " ..
            tostring(clock.comboRate or 0) ..
            "% of hands"
        )
    end

    table.insert(
        lines,
        tostring(clock.iters or SIMULATION_ITERATIONS) ..
        " simulated games"
    )

    return table.concat(lines, "\n")
end

function comboDisplayName(combo)
    if
        combo ~= nil
        and combo.cardNames ~= nil
        and #combo.cardNames > 0
    then
        return table.concat(combo.cardNames, " + ")
    end

    if combo ~= nil then
        local parts = {}

        if combo.a ~= nil then
            table.insert(parts, combo.a)
        end

        if combo.b ~= nil then
            table.insert(parts, combo.b)
        end

        if #parts > 0 then
            return table.concat(parts, " + ")
        end
    end

    return "Unknown combo"
end

function playerColorRgb(playerColor)
    local colors = {
        White  = {1.00, 1.00, 1.00},
        Brown  = {0.44, 0.23, 0.09},
        Red    = {0.86, 0.10, 0.09},
        Orange = {0.96, 0.39, 0.11},
        Yellow = {0.91, 0.90, 0.17},
        Green  = {0.19, 0.70, 0.17},
        Teal   = {0.13, 0.69, 0.61},
        Blue   = {0.12, 0.53, 1.00},
        Purple = {0.63, 0.13, 0.94},
        Pink   = {0.96, 0.44, 0.81},
        Grey   = {0.50, 0.50, 0.50},
        Black  = {0.25, 0.25, 0.25}
    }

    return colors[tostring(playerColor)] or COLOR_WHITE
end

function bracketColor(bracket)
    if bracket == 1 then
        return {0.30, 1.00, 0.45}
    elseif bracket == 2 then
        return {0.38, 0.65, 1.00}
    elseif bracket == 3 then
        return {0.92, 0.72, 0.12}
    elseif bracket == 4 then
        return {1.00, 0.55, 0.20}
    else
        return {1.00, 0.35, 0.35}
    end
end

function findCardInMap(cardMap, name)
    if cardMap == nil or name == nil then
        return nil
    end

    local key = string.lower(name)

    if cardMap[key] ~= nil then
        return cardMap[key]
    end

    local split = string.find(key, " // ", 1, true)

    if split ~= nil then
        local front = string.sub(key, 1, split - 1)
        return cardMap[front]
    end

    return nil
end

function getOracleText(card)
    if card == nil then
        return ""
    end

    if card.oracle_text ~= nil and card.oracle_text ~= "" then
        return card.oracle_text
    end

    if card.card_faces ~= nil then
        local pieces = {}

        for _, face in ipairs(card.card_faces) do
            if face.oracle_text ~= nil and face.oracle_text ~= "" then
                table.insert(pieces, face.oracle_text)
            end
        end

        return table.concat(pieces, "\n")
    end

    return ""
end

function cleanCardName(name)
    if name == nil then
        return "(unnamed)"
    end

    name = tostring(name)
    name = name:gsub("\r\n", "\n")
    name = name:gsub("\r", "\n")

    local firstLine = name:match("^[^\n]+")

    if firstLine ~= nil then
        name = firstLine
    end

    name = name:gsub("^%s+", "")
    name = name:gsub("%s+$", "")

    if name == "" then
        return "(unnamed)"
    end

    return name
end

function shuffle(values, rng)
    for i = #values, 2, -1 do
        local j = math.floor(rng() * i) + 1
        values[i], values[j] = values[j], values[i]
    end
end

function countLands(cards)
    local count = 0

    for _, card in ipairs(cards) do
        if card.land then
            count = count + 1
        end
    end

    return count
end

function quantile(values, p)
    if values == nil or #values == 0 then
        return nil
    end

    local copy = {}

    for i = 1, #values do
        copy[i] = values[i]
    end

    table.sort(copy)

    local index = math.floor(p * #copy) + 1
    index = math.max(1, math.min(#copy, index))

    return copy[index]
end

function clamp01(value)
    return math.max(0, math.min(1, value))
end

function roundNumber(value)
    return math.floor(value + 0.5)
end

function roundToTenth(value)
    return math.floor(value * 10 + 0.5) / 10
end
