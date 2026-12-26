local Calendar = {}

local months = {
    "January", "February", "March", "April", "May", "June",
    "July", "August", "September", "October", "November", "December",
}
local monthLengths = {31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31}
local weekdays = {"Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"}
local epoch = 2001

local function leap(year)
    return year % 4 == 0 and (year % 100 ~= 0 or year % 400 == 0)
end

local function monthLength(year, month)
    return monthLengths[month] + ((month == 2 and leap(year)) and 1 or 0)
end

local function leapYearsThrough(year)
    return year // 4 - year // 100 + year // 400
end

local function dateFromOffset(offset)
    local year = epoch
    while offset >= 365 + (leap(year) and 1 or 0) do
        offset = offset - 365 - (leap(year) and 1 or 0)
        year = year + 1
    end
    local month = 1
    while offset >= monthLength(year, month) do
        offset = offset - monthLength(year, month)
        month = month + 1
    end
    return year, month, offset + 1
end

local function weekday(year, month, day)
    local offset = 365 * (year - epoch) + leapYearsThrough(year - 1) - leapYearsThrough(epoch - 1)
    for index = 1, month - 1 do offset = offset + monthLength(year, index) end
    return (offset + day) % 7 -- January 1, 2001 was a Monday.
end

-- Holiday flags that extend the game's non-working days.
local holidays = {
    [101] = true, [211] = true, [429] = true, [503] = true, [504] = true,
    [505] = true, [720] = true, [915] = true, [1103] = true, [1123] = true,
    [1223] = true,
}

local function holiday(year, month, day)
    if holidays[month * 100 + day] then return true end
    return ((month == 1 and day >= 8 and day <= 14) or (month == 11 and day >= 8 and day <= 14))
        and weekday(year, month, day) == 1
end

local function offDay(year, month, day)
    local weekDay = weekday(year, month, day)
    return weekDay == 0
        or holiday(year, month, day)
        or (weekDay == 1 and holiday(year, month, day - 1))
end

local function events(year, month, day, championshipWins, cupWins)
    local weekDay = weekday(year, month, day)
    local occurrence = (day - 1) // 7 + 1
    local flags = 0
    if month == 11 and weekDay == 0 and occurrence <= 4
        and (occurrence == 1 or championshipWins >= occurrence - 1) then
        flags = flags | (1 << (23 + occurrence))
    end
    if month == 6 and weekDay == 6 then
        if occurrence == 1 then flags = flags | (1 << 28) end
        if occurrence == 2 and cupWins > 0 then flags = flags | (1 << 29) end
    end
    if weekDay == 6 and occurrence % 2 == 0 and occurrence <= 4 then
        flags = flags | (1 << 22)
    end
    if offDay(year, month, day) then return flags end

    if (weekDay == 2 and (year > epoch or month > 1 or day > 2))
        or (weekDay == 1 and offDay(year, month, day + 1))
        or (weekDay == 6 and offDay(year, month, day + 2) and offDay(year, month, day + 3)) then
        flags = flags | (1 << 20)
    end
    if day == 21 or (day == 20 and offDay(year, month, 21))
        or (day == 19 and offDay(year, month, 20) and offDay(year, month, 21))
        or (day == 18 and offDay(year, month, 19) and offDay(year, month, 20) and offDay(year, month, 21)) then
        flags = flags | (1 << 21)
    end
    return flags
end

local function eventNames(flags)
    local names = {}
    for index = 0, 8 do
        local record = 0x081980D4 + 68 * index
        if flags & mem.u32(record) ~= 0 then
            local name = mem.read(record + 4, 64):match("^[^%z]*")
            names[#names + 1] = name
        end
    end
    return table.concat(names, " · ")
end

local lastYear, lastMonth = dateFromOffset(0xFFFF)
local firstMonth = epoch * 12
local endMonth = lastYear * 12 + lastMonth - 1

function Calendar.read(ui)
    local year, month, day = dateFromOffset(mem.u16(0x02013D70))
    local currentMonth = year * 12 + month - 1
    local shown = math.floor(tonumber(ui.calendarMonth) or 0)
    shown = shown == 0 and currentMonth or math.min(endMonth, math.max(firstMonth, shown))
    local shownYear, shownMonth = shown // 12, shown % 12 + 1
    local length = monthLength(shownYear, shownMonth)
    local selected = math.floor(tonumber(ui.calendarDay) or 0)
    selected = selected > 0 and math.min(selected, length) or (shown == currentMonth and day or 1)
    local championshipWins = mem.u16(0x02013D7E)
    local cupWins = mem.u16(0x02013D80)
    local out = {
        monthIndex = shownMonth,
        year = shownYear,
        month = months[shownMonth] .. " " .. shownYear,
        current = ("Game date  %d %s %d"):format(day, months[month], year),
        previous = math.max(firstMonth, shown - 1),
        next = math.min(endMonth, shown + 1),
        noPrevious = shown == firstMonth,
        noNext = shown == endMonth,
        selected = ("%s, %d %s"):format(weekdays[weekday(shownYear, shownMonth, selected) + 1],
            selected, months[shownMonth]),
        days = {},
    }
    local first = weekday(shownYear, shownMonth, 1)
    out.sixWeeks = first + length > 35
    for slot = 1, 42 do
        local number = slot - first
        if number >= 1 and number <= length then
            local flags = events(shownYear, shownMonth, number, championshipWins, cupWins)
            out.days["day" .. slot] = {
                number = number,
                today = shown == currentMonth and number == day,
                selected = number == selected,
                off = offDay(shownYear, shownMonth, number),
                marked = flags ~= 0,
                duel = flags & 0x3F400000 ~= 0,
            }
            if number == selected then
                out.event = flags ~= 0 and eventNames(flags) or "No scheduled events."
            end
        end
    end
    return out
end

return Calendar
