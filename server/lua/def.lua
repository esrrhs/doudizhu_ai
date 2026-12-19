package "DoudizhuDef"

-- 牌面与牌型的两套写法只在这里转换:
--   引擎侧 = 训练侧的紧凑写法, 一个字符一张牌 (3456789 T J Q K A 2 B小王 R大王), 过牌写 "-"
--   前端   = 点数或「点数+花色」("3" / "3S" / "10H" / "BJ" / "RJ")
--            花色 S黑桃 H红桃 C梅花 D方块；宿主发牌是真实 52 张随机花色
-- 其余各层只认其中一种, 转换全部收在这个文件里。

local CHARS = { "3", "4", "5", "6", "7", "8", "9", "T", "J", "Q", "K", "A", "2", "B", "R" }
local SYMBOLS = { "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K", "A", "2", "BJ", "RJ" }
local SUIT_SET = { S = true, H = true, C = true, D = true }

-- 引擎 CardType 序号 0..14 -> 中文名, 与 Java CardType.getDescription 对齐
local TYPE_NAMES = {
    "过牌", "单张", "对子", "三张", "三带一", "三带二", "顺子", "连对",
    "飞机不带", "飞机带单", "飞机带对", "四带两单", "四带两对", "炸弹", "火箭(王炸)"
}

local ROLE_NAMES = { landlord = "地主", farmer = "农民" }

function RankCount()
    return 15
end

function TypeName(t)
    if t == nil or t < 0 or t > 14 then
        return "?"
    end
    return TYPE_NAMES[t + 1]
end

function RoleName(r)
    if r == nil then
        return "待定"
    end
    local n = ROLE_NAMES[r]
    if n == nil then
        return "待定"
    end
    return n
end

function SymbolOfChar(ch)
    local i = 1
    while i <= 15 do
        if CHARS[i] == ch then
            return SYMBOLS[i]
        end
        i = i + 1
    end
    return nil
end

-- "3S"/"10H"/"BJ"/"3" -> 纯点数符号
function RankOfSymbol(sym)
    if sym == nil then
        return nil
    end
    local s = string.upper(string.trim(tostring(sym)))
    if s == "BJ" or s == "RJ" then
        return s
    end
    local last = string.sub(s, -1)
    if SUIT_SET[last] == true then
        return string.sub(s, 1, -2)
    end
    return s
end

local function char_of_rank_symbol(rank)
    local j = 1
    while j <= 15 do
        if SYMBOLS[j] == rank then
            return CHARS[j]
        end
        j = j + 1
    end
    return nil
end

-- "33T" 或 "3S3HTC...BJ" -> {"3","3","10"} / {"3S","3H","10C","BJ"}
function CardsToSymbols(cards)
    local out = {}
    if cards == nil or cards == "" or cards == "-" then
        return out
    end
    local suited = string.find(cards, "[SHCD]") ~= nil
        or string.find(cards, "BJ") ~= nil
        or string.find(cards, "RJ") ~= nil
    if not suited then
        local i = 1
        while i <= string.len(cards) do
            local sym = SymbolOfChar(string.sub(cards, i, i))
            if sym ~= nil then
                out[#out + 1] = sym
            end
            i = i + 1
        end
        return out
    end
    local i = 1
    local n = string.len(cards)
    while i <= n do
        local two = string.sub(cards, i, i + 1)
        if two == "BJ" or two == "RJ" then
            out[#out + 1] = two
            i = i + 2
        else
            local ch = string.sub(cards, i, i)
            local su = string.sub(cards, i + 1, i + 1)
            local sym = SymbolOfChar(ch)
            if sym ~= nil and SUIT_SET[su] == true then
                out[#out + 1] = sym .. su
                i = i + 2
            else
                i = i + 1
            end
        end
    end
    return out
end

-- {"3S","10H","BJ"} / {"3","10"} -> 引擎紧凑点数 "3TB"；花色剥掉。
function SymbolsToCards(list)
    local idxs = {}
    local i = 1
    while list ~= nil and i <= #list do
        local rank = RankOfSymbol(list[i])
        local j = 1
        while j <= 15 do
            if SYMBOLS[j] == rank then
                idxs[#idxs + 1] = j
                break
            end
            j = j + 1
        end
        i = i + 1
    end
    table.sort(idxs)
    local out = ""
    local k = 1
    while k <= #idxs do
        out = out .. CHARS[idxs[k]]
        k = k + 1
    end
    return out
end

-- 前端选牌列表 -> 宿主 apply 用的花色串 ("3S5H" / "BJ")；无花色时退回纯点数。
function SymbolsToSuited(list)
    if list == nil or #list == 0 then
        return ""
    end
    local any_suit = false
    local i = 1
    while i <= #list do
        local s = string.upper(string.trim(tostring(list[i])))
        if s ~= "BJ" and s ~= "RJ" then
            local last = string.sub(s, -1)
            if SUIT_SET[last] == true then
                any_suit = true
                break
            end
        end
        i = i + 1
    end
    if not any_suit then
        return SymbolsToCards(list)
    end
    local out = ""
    i = 1
    while i <= #list do
        local s = string.upper(string.trim(tostring(list[i])))
        if s == "BJ" or s == "RJ" then
            out = out .. s
        else
            local last = string.sub(s, -1)
            local rank = RankOfSymbol(s)
            local ch = char_of_rank_symbol(rank)
            if ch ~= nil and SUIT_SET[last] == true then
                out = out .. ch .. last
            end
        end
        i = i + 1
    end
    return out
end

-- 把纯点数提示贴到当前手牌的真实花色上 (按手牌顺序消耗)
function AttachSuits(hand_list, rank_list)
    local pool = {}
    local i = 1
    while hand_list ~= nil and i <= #hand_list do
        local sym = tostring(hand_list[i])
        local rank = RankOfSymbol(sym)
        if pool[rank] == nil then
            pool[rank] = {}
        end
        local bucket = pool[rank]
        bucket[#bucket + 1] = sym
        i = i + 1
    end
    local out = {}
    i = 1
    while rank_list ~= nil and i <= #rank_list do
        local need = tostring(rank_list[i])
        local rank = RankOfSymbol(need)
        local bucket = pool[rank]
        if bucket ~= nil and #bucket > 0 then
            out[#out + 1] = bucket[1]
            local rest = {}
            local k = 2
            while k <= #bucket do
                rest[#rest + 1] = bucket[k]
                k = k + 1
            end
            pool[rank] = rest
        else
            out[#out + 1] = need
        end
        i = i + 1
    end
    return out
end

function CardsToText(cards)
    local list = CardsToSymbols(cards)
    if #list == 0 then
        return "不出"
    end
    return table.concat(list, ",")
end

-- 一手牌的线格式 "type:mainRank:cards" -> {type=, rank=, cards=}
function ParseMove(text)
    if text == nil or text == "" then
        return nil
    end
    local p = string.split(text, ":")
    if #p < 3 then
        return nil
    end
    return { type = math.floor(tonumber(p[1]) or -1), rank = math.floor(tonumber(p[2]) or 0), cards = p[3] }
end

-- 宿主的 decide 回包 "chosen|seat|p:cards,p:cards,..."
function ParseDecision(text)
    if text == nil or text == "" then
        return nil
    end
    local parts = string.split(text, "|")
    if #parts < 3 then
        return nil
    end
    local chosen = ParseMove(parts[1])
    if chosen == nil then
        return nil
    end
    local ret = { chosen = chosen, seat = math.floor(tonumber(parts[2]) or 0), evals = {} }
    local items = string.split(parts[3], ",")
    local i = 1
    while i <= #items do
        local ev = string.split(items[i], ":")
        if #ev >= 2 then
            local p = tonumber(ev[1])
            if p ~= nil then
                -- 前端显示的是百分数, 保留一位小数 (与 Java 版的 round(p*1000)/10 一致)
                ret.evals[#ret.evals + 1] = {
                    cards = CardsToText(ev[2]),
                    probability = math.floor(p * 1000 + 0.5) / 10
                }
            end
        end
        i = i + 1
    end
    return ret
end

-- 引擎的 "seat:type:rank:cards" (出牌历史里的一项)
function ParseHistory(text)
    local p = string.split(text, ":")
    if #p < 4 then
        return nil
    end
    return {
        seat = math.floor(tonumber(p[1]) or -1),
        type = math.floor(tonumber(p[2]) or -1),
        rank = math.floor(tonumber(p[3]) or 0),
        cards = p[4]
    }
end

-- 宿主 apply 的回包只有 "type:mainRank", 记日志时要拿牌型序号
function MoveType(text)
    if text == nil or text == "" then
        return -1
    end
    local p = string.split(text, ":")
    return math.floor(tonumber(p[1]) or -1)
end

-- doudizhu.legal 的 "type:rank:cards|..." -> 一手牌列表
function ParseMoves(text)
    local out = {}
    if text == nil or text == "" then
        return out
    end
    local list = string.split(text, "|")
    local i = 1
    while i <= #list do
        local m = ParseMove(list[i])
        if m ~= nil then
            out[#out + 1] = m
        end
        i = i + 1
    end
    return out
end

function HasPass(text)
    local moves = ParseMoves(text)
    local i = 1
    while i <= #moves do
        if moves[i].type == 0 then
            return true
        end
        i = i + 1
    end
    return false
end

function Symbols()
    return SYMBOLS
end

-- 记牌器: 15 个点数各占一格, 值 = 已经打出的张数。键全部预置成 0, 空场时也是 15 格。
function PlayedStats(history)
    local stats = {}
    local i = 1
    while i <= 15 do
        stats[SYMBOLS[i]] = 0
        i = i + 1
    end
    local h = 1
    while history ~= nil and h <= #history do
        local m = ParseHistory(history[h])
        if m ~= nil and m.type ~= 0 then
            local cs = CardsToSymbols(m.cards)
            local c = 1
            while c <= #cs do
                local rank = RankOfSymbol(cs[c])
                stats[rank] = (stats[rank] or 0) + 1
                c = c + 1
            end
        end
        h = h + 1
    end
    return stats
end
