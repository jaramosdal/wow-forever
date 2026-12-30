local _, ns = ...

local locale = GetLocale()
if locale ~= "esES" and locale ~= "esMX" then
    return
end

local L = ns.L

L["LOCK_POSITION"] = "Bloquear posición"
L["LOCK_POSITION_DESC"] = "Bloquea el contador de Fragmentos de alma. Desmárcalo para arrastrarlo con el botón izquierdo."
L["OFFSET_X"] = "Desplazamiento horizontal"
L["OFFSET_X_DESC"] = "Desplazamiento horizontal respecto a la parte inferior del marco del jugador."
L["OFFSET_Y"] = "Desplazamiento vertical"
L["OFFSET_Y_DESC"] = "Desplazamiento vertical respecto a la parte inferior del marco del jugador."
L["DRAG_TOOLTIP"] = "Arrastra con clic izquierdo para moverlo."
L["MSG_LOCKED"] = "SoulShardCounter: Posición bloqueada."
L["MSG_UNLOCKED"] = "SoulShardCounter: Posición desbloqueada. Arrastra el contador para moverlo."
L["MSG_RESET"] = "SoulShardCounter: Posición restablecida."
L["MSG_COMBAT_BLOCKED"] = "SoulShardCounter: No se pueden abrir las opciones en combate."
L["MSG_USAGE"] = "Comandos de SoulShardCounter: /ssc [lock | unlock | reset]"
