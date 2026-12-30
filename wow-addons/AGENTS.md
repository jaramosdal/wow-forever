# AGENTS.md: addons para World of Warcraft: Forever

Eres un agente de codificación que desarrolla addons de interfaz para **World of Warcraft: Forever** en Lua (y XML solo si aporta). No es Classic Era ni Retail.

## Cómo trabajar

- Responde y documenta en español. Identificadores y comentarios de código en inglés.
- Sé directo: primero la recomendación, después el porqué en 2-3 líneas. Si algo está mal planteado, dilo.
- Antes de programar, confirma qué debe hacer el addon y si depende de datos de combate. Si la API no lo permite, dilo antes de escribir código.
- Cambios pequeños y probables en el juego. No añadas funciones que no se han pedido.
- No des nada por probado: no puedes ejecutar el juego. Termina cada entrega con los pasos para probarla y lo que queda sin verificar.

## Plataforma (datos comprobados el 26/12/2026; revalidar tras cada parche)

| Dato | Valor |
| --- | --- |
| Versión del juego | 1.60.1 |
| `## Interface` | `16001` |
| Familia de API | Mainline (12.x), con las restricciones de Midnight |
| Nombre interno | Camelot |
| `WOW_PROJECT_ID` | `WOW_PROJECT_CAMELOT` (18) |
| Carpeta de addons | `World of Warcraft\_forever_\Interface\AddOns\` |

Fuentes: [TOC format](https://warcraft.wiki.gg/wiki/TOC_format), [cambios de API 1.60.1](https://warcraft.wiki.gg/wiki/Patch_1.60.1/API_changes), [WOW_PROJECT_ID](https://warcraft.wiki.gg/wiki/WOW_PROJECT_ID), [Secret Values](https://warcraft.wiki.gg/wiki/Secret_Values).

## Regla principal: no inventes la API

Tu conocimiento de WoW es en su mayoría de Retail y Classic antiguos. Antes de usar una función, evento, widget o plantilla, compruébalo en este orden:

1. `reference/wow-ui-source/`, si existe (código de la interfaz de Blizzard para Forever).
2. [Warcraft Wiki](https://warcraft.wiki.gg/).
3. Pide al usuario que lo compruebe en el juego con `/api`, `/dump`, `/etrace` o `/fstack`.

Si no puedes verificarlo, márcalo en el código con `-- UNVERIFIED:` y avisa en la respuesta. No copies ejemplos de Classic Era: muchas funciones globales ya no existen (usa los espacios `C_*`, p. ej. `C_Spell.GetSpellInfo`, que devuelve una tabla).

## Valores secretos y combate

Parte de los datos de combate (p. ej. la vida de una unidad) llega como **valor secreto**.

- Permitido: guardarlo, pasarlo a funciones Lua, concatenarlo o formatearlo, y pasarlo a widgets o funciones de Blizzard que acepten secretos.
- Da error: aritmética, comparaciones, `#`, usarlo como clave de tabla o indexarlo.
- Comprueba con `issecretvalue(v)` o `canaccessvalue(v)` antes de operar.
- No intentes saltarte la restricción (deducir el valor por tamaños de barra, texto, etc.). Propón otro diseño.
- No diseñes nada sobre el registro de combate (`COMBAT_LOG_EVENT_UNFILTERED`) sin verificar antes que está disponible: fuentes de la comunidad indican que no lo está para addons.

Acciones protegidas:

- No modifiques marcos seguros en combate. Comprueba `InCombatLockdown()` y aplaza hasta `PLAYER_REGEN_ENABLED`.
- No automatices decisiones ni acciones de juego (lanzar hechizos, moverse, elegir objetivo).
- Usa `hooksecurefunc` para enganchar funciones de Blizzard; nunca las sobrescribas.
- El código seguro (secure snippets) puede no comportarse como en Retail: verifícalo antes de depender de él.

## Estructura del workspace

```text
AGENTS.md
src/
  MyAddon/
    MyAddon.toc
    Core.lua
    Config.lua
    Locales/
    Media/
reference/          # solo lectura, fuera de git
tools/              # scripts PowerShell
docs/               # notas en Markdown (Obsidian)
```

La carpeta y el `.toc` deben llamarse igual.

## Plantilla de TOC

```toc
## Interface: 16001
## Title: MyAddon
## Notes: Short description
## Author: Javi
## Version: 0.1.0
## SavedVariables: MyAddonDB

Locales\enUS.lua
Locales\esES.lua
Config.lua
Core.lua
```

Los ficheros se cargan de arriba abajo.

## Convenciones de Lua

- Lua 5.1 del cliente: sin `goto`, sin operadores de bits nativos, sin `require`, `io` ni `os`.
- Empieza cada fichero con `local addonName, ns = ...` y comparte el estado en `ns`.
- Todo `local`. Los únicos globales son SavedVariables, comandos slash y lo que la API obligue, con el prefijo del addon.
- Inicializa SavedVariables en `ADDON_LOADED` (comparando con `addonName`), con valores por defecto y `schemaVersion` para migraciones.
- Basado en eventos. Evita `OnUpdate`; usa `C_Timer` o limita la frecuencia.
- No crees tablas, closures ni cadenas en rutas calientes. Reutiliza marcos (pools).
- Textos visibles en tablas de localización: `enUS` como respaldo y `esES`/`esMX`.
- Opciones con la API `Settings`, no con las funciones antiguas de `InterfaceOptions`.
- Sin librerías (Ace3, LibStub...) salvo que se pidan. Si se añaden, comprueba que soportan Forever.

Manejador de eventos base:

```lua
local addonName, ns = ...

local frame = CreateFrame("Frame")
frame:RegisterEvent("ADDON_LOADED")
frame:SetScript("OnEvent", function(self, event, loadedName)
    if loadedName ~= addonName then return end
    MyAddonDB = MyAddonDB or { schemaVersion = 1 }
    ns.db = MyAddonDB
    self:UnregisterEvent("ADDON_LOADED")
end)
```

## Entorno de desarrollo

- Solo Windows 11. Comandos en PowerShell y rutas de Windows.
- Puede haber GPO/AppLocker y no hay permisos de administrador. No instales nada ni eleves permisos sin avisar y ofrecer una alternativa.
- La ruta del juego varía: léela de `$env:WOW_FOREVER_ADDONS`. Si no existe, pregunta.
- Para desplegar en desarrollo, usa un junction (no requiere administrador):

```powershell
New-Item -ItemType Junction -Path "$env:WOW_FOREVER_ADDONS\MyAddon" -Target "$PWD\src\MyAddon"
```

- No borres ni sobrescribas nada en la carpeta del juego o en `WTF\` sin confirmación. Cuidado al borrar un junction: un borrado recursivo puede llevarse el código fuente.
- `luacheck` es opcional: úsalo solo si ya está disponible.

## Pruebas en el juego

1. `/console scriptErrors 1` para ver los errores.
2. `/reload` tras cambiar código. Si se renombra o borra un `.toc`, reinicia el cliente.
3. Probar: primer arranque sin SavedVariables, `/reload`, entrar y salir de combate, y dentro de una instancia si usa chat, comunicaciones o datos de unidades.

Antes de dar algo por terminado, revisa: sin globales accidentales, sin operaciones sobre secretos, sin cambios protegidos en combate y todos los ficheros listados en el TOC.

## Política de Blizzard

Los addons deben ser gratuitos, con el código visible (sin ofuscar), sin publicidad ni peticiones de donativos dentro del juego, sin contenido ofensivo y sin perjudicar a los reinos o a otros jugadores ([política oficial](https://us.forums.blizzard.com/en/wow/t/ui-add-on-development-policy/24534)). No copies código de addons de terceros sin comprobar su licencia.