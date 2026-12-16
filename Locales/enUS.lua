-- English is the base: the English text itself is the key. Every other language only overrides what it
-- translates; anything missing falls back to English automatically.
local ADDON, ns = ...

local L = setmetatable({}, { __index = function(_, k) return k end })
ns.L = L
