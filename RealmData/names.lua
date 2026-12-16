-- PremadeCompass - language names for the flag tooltip (own translations)
local _, ns = ...

local order = { "german", "british", "french", "spanish", "italian", "portuguese", "russian",
                "american", "brazilian", "oceanic", "mexican" }
local names = {
    enUS = { "German", "English (UK)", "French", "Spanish", "Italian", "Portuguese", "Russian",
             "English (US)", "Portuguese (Brazil)", "English (Oceanic)", "Spanish (Latin America)" },
    deDE = { "Deutsch", "Englisch (UK)", "Französisch", "Spanisch", "Italienisch", "Portugiesisch", "Russisch",
             "Englisch (US)", "Portugiesisch (Brasilien)", "Englisch (Ozeanien)", "Spanisch (Lateinamerika)" },
    frFR = { "Allemand", "Anglais (UK)", "Français", "Espagnol", "Italien", "Portugais", "Russe",
             "Anglais (US)", "Portugais (Brésil)", "Anglais (Océanie)", "Espagnol (Amérique latine)" },
    esES = { "Alemán", "Inglés (RU)", "Francés", "Español", "Italiano", "Portugués", "Ruso",
             "Inglés (EE. UU.)", "Portugués (Brasil)", "Inglés (Oceanía)", "Español (Latinoamérica)" },
    itIT = { "Tedesco", "Inglese (UK)", "Francese", "Spagnolo", "Italiano", "Portoghese", "Russo",
             "Inglese (USA)", "Portoghese (Brasile)", "Inglese (Oceania)", "Spagnolo (America Latina)" },
    ptBR = { "Alemão", "Inglês (RU)", "Francês", "Espanhol", "Italiano", "Português", "Russo",
             "Inglês (EUA)", "Português (Brasil)", "Inglês (Oceania)", "Espanhol (América Latina)" },
    ruRU = { "Немецкий", "Английский (Великобритания)", "Французский", "Испанский", "Итальянский", "Португальский", "Русский",
             "Английский (США)", "Португальский (Бразилия)", "Английский (Океания)", "Испанский (Латинская Америка)" },
}
names.esMX = names.esES

ns.LANG_ORDER = order
ns.COUNTRYNAMES = {}
for loc, list in pairs(names) do
    local t = {}
    for i, key in ipairs(order) do t[key] = list[i] end
    ns.COUNTRYNAMES[loc] = t
end
