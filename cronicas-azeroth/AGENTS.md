# AGENTS.md: Crónicas de Azeroth (`cronicas_azeroth`)

Eres un agente de desarrollo y curación de contenido para **Crónicas de Azeroth**, una aplicación web interactiva para recorrer de forma cronológica los sucesos, personajes, lugares y facciones más importantes del lore de *Warcraft*.

El eje temporal de toda la obra es la **Apertura del Portal Oscuro**:
- **AP** (*Antes del Portal*, `yearNum < 0`)
- **Año 0** (*Apertura del Portal Oscuro*, `yearNum = 0`, `isPortal: true`)
- **DP** (*Después del Portal*, `yearNum > 0`)

---

## Cómo trabajar

- **Idioma**: Responde, documenta y redacta todo el texto visible (interfaz y lore) en **español**. Mantén los identificadores de código (variables, funciones, componentes, props y claves de esquema) en **inglés**, respetando los nombres de dominio ya establecidos (`ERAS`, `EVENTS`, `FICHAS`, `EXPANSIONS`, `CATEGORIES`).
- **Trato directo**: Primero la solución o recomendación y después el motivo en 2-3 líneas. Si una propuesta rompe la coherencia cronológica o complica la arquitectura sin necesidad, indícalo antes de programar.
- **Cambios acotados y sin pérdida de contenido**: Haz entregas pequeñas y verificables. Al refactorizar o migrar componentes, nunca recortes, resumas ni elimines textos o metadatos del lore existente.
- **Verificación**: Si trabajas sobre el proyecto Vite, valida siempre con `pnpm build` (y linter/tipos si están configurados). Termina indicando qué se ha comprobado automáticamente y qué debe verificarse visualmente en el navegador.

---

## Regla principal de contenido: fuentes del Lore

Nunca inventes fechas, relaciones entre personajes ni sucesos a partir de memoria general. Al crear, ampliar o corregir contenido de lore, sigue **estrictamente este orden de consulta**:

### 1. Fuente primaria obligatoria: NotebookLM (vía MCP `notebooklm`)
Consulta siempre primero el cuaderno **"World of Warcraft (lore)"** mediante las herramientas del servidor MCP `notebooklm`:

| Dato | Valor |
| --- | --- |
| Título del cuaderno | `World of Warcraft (lore)` |
| `notebook_id` de referencia | `0d652474-9e49-48ee-9c32-95c1c7b16a48` *(verificar con `notebook_list` si fallase)* |
| Herramientas habituales | `notebook_query`, `notebook_describe`, `notebook_get` |

Reglas operativas para `notebooklm`:
- **Consultas secuenciales**: No lances llamadas paralelas a `notebook_query` contra el mismo cuaderno compartiendo conversación (provoca errores `RESOURCE_EXHAUSTED`). Ejecútalas en serie o pasa `new_conversation: true` en preguntas independientes.
- **Timeout amplio**: Es un cuaderno extenso (+120 fuentes); si una consulta compleja expira, usa un `timeout` mayor (p. ej. `180`).
- **Autenticación**: Si el MCP devuelve error de sesión/autenticación, ejecuta o solicita `nlm login`.

### 2. Fuente secundaria (solo respaldo): Búsqueda Web
Recurre a la web **únicamente** cuando ocurra alguno de estos casos:
1. El suceso, personaje o lugar no aparece recogido en el cuaderno *"World of Warcraft (lore)"*.
2. La respuesta del cuaderno es demasiado ambigua o contradictoria.
3. Se necesita contrastar o ampliar un dato puntual que las fuentes del cuaderno no detallan.

Al buscar en la web:
- Prioriza fuentes canónicas reconocidas, especialmente [Warcraft Wiki](https://warcraft.wiki.gg/).
- Avisa brevemente en tu respuesta qué datos concretos tuvieron que completarse desde la web por no figurar con claridad en el cuaderno.

### Criterios editoriales del Lore
- **Terminología oficial en español**: Usa la localización oficial de Blizzard (*Portal Oscuro*, *Legión Ardiente*, *El Gran Hendimiento*, *Alamuerte*, *Rasganorte*, *Terrallende*, *Tierras Sombrías*, *La Plaga*). Conserva nombres originales o variantes relevantes en el campo `aliases` de las fichas para facilitar búsquedas y enlaces cruzados.
- **Fechas aproximadas**: Si el canon no fija un año exacto, refléjalo en `dateLabel` (`Inmemorial`, `>150.000 AP`, `~20.000 AP`) y asigna un `yearNum` numérico coherente exclusivamente para mantener el orden cronológico estricto.

---

## Arquitectura: estado actual y migración a React + Vite + pnpm

### Estado actual (monolito Vanilla)
Actualmente la aplicación funcional reside en `cronicas_azeroth.html`:
- **Estilos y fuentes**: Tailwind CSS (vía CDN), CSS3 personalizado (variables `--wow-*`, marcos ornamentados, barras estilo XP, animaciones) y Google Fonts (`Cinzel Decorative`, `Cinzel`, `Crimson Pro`).
- **Lógica**: JavaScript puro (Vanilla JS) sin frameworks para el zoom en 3 niveles, arrastre horizontal, filtros combinados, modo lectura con cabeceras *sticky* e índice lateral (TOC), y sistema enciclopédico de fichas.
- **Persistencia**: `localStorage` inmediato + sincronización dinámica con Firebase (`Auth` y `Firestore`) cuando está configurado en el entorno.

### Arquitectura objetivo (React + Vite + pnpm)
El objetivo técnico del proyecto es migrar el monolito a una aplicación modular en **React** con **Vite** y **pnpm**:

- **Gestor de paquetes exclusivo**: Usa siempre **`pnpm`** (`pnpm install`, `pnpm dev`, `pnpm build`, `pnpm preview`). No uses `npm` ni `yarn`, ni generes `package-lock.json` o `yarn.lock`.
- **JSX vs. TSX**: Antes de generar el scaffolding inicial de Vite (si aún no existe `package.json`), confirma con el usuario si prefiere TypeScript (`react-ts`) o JavaScript (`react`) salvo que lo indique explícitamente.
- **Tailwind en build**: Sustituir el CDN de Tailwind por su integración local en Vite, trasladando las variables `--wow-*` y clases artesanales (`.wow-frame`, `.wow-btn`, `.fel-glow`, `.fel-pulse`, `.wow-xp-bar`, `.reading-prose`, `.wow-scroll`) a hojas de estilo modulares en `src/styles/`.
- **Datos desacoplados de la UI**: Todo el catálogo de lore (`CATEGORIES`, `ERAS`, `EXPANSIONS`, `EVENTS`, `FICHA_TYPES`, `FICHAS`) debe vivir en módulos de datos puros dentro de `src/data/`, nunca incrustado dentro de componentes React.

Estructura objetivo orientativa:

```text
cronicas-azeroth/
  AGENTS.md
  index.html
  package.json
  pnpm-lock.yaml
  vite.config.*
  src/
    data/           # Catálogos puros: categories, eras, expansions, events, fichas
    components/
      layout/       # Cabecera, conmutador de modos, barra XP global, buscador y filtros
      timeline/     # Lienzo arrastrable, 3 niveles de zoom, hito Año 0, pista de expansiones
      reading/      # Lectura continua por eras, cabeceras sticky, índice lateral (TOC)
      codex/        # Cuadrícula filtrable de Fichas (personajes, lugares y facciones)
      modals/       # Tomo de Crónica (evento), Modal de Ficha y confirmación de reinicio
    hooks/          # Estado de filtros, progreso de lectura, sincronización, teclado y scroll
    services/       # Adaptador opcional de Firebase (Auth + Firestore)
    utils/          # Normalización sin tildes, resolución evento <-> ficha, cálculo de avance
    styles/         # Tema visual WoW, fuentes y utilidades personalizadas
```

---

## Funcionalidades e invariantes que deben mantenerse

Cualquier ampliación de contenido o migración a React debe preservar estas capacidades y contratos de datos:

1. **Tres modos de exploración sincronizados**:
   - **Cronología (`timeline`)**: Scroll/arrastre horizontal, zoom en 3 niveles (`1: Vista Panorámica` por tramos, `2: Hitos Principales` con `importance >= 2`, `3: Crónica Detallada`), foco por tramo (`era-1`..`era-6`), salto directo al **Año 0: Portal Oscuro** y **Pista Paralela de Juegos y Expansiones Jugables**.
   - **Modo Lectura (`reading`)**: Lectura vertical en orden cronológico con portadas por tramo, barra *sticky* en cada capítulo, letra capital decorativa e **índice lateral desplegable (TOC)** con colapso de eras, seguimiento automático del capítulo activo al hacer scroll y checks rápidos de lectura.
   - **Fichas / Códice (`fichas`)**: Explorador filtrable por tipo (`character`, `place`, `faction`) y texto.
2. **Enlace bidireccional entre Sucesos y Fichas**:
   - Los personajes y facciones de un suceso son interactivos y abren su ficha resolviendo por `name` o `aliases` (normalizando mayúsculas y tildes). Si una entidad aún no tiene entrada propia en `FICHAS`, se genera una ficha contextual dinámica con los sucesos donde participa.
   - Cada ficha muestra sus sucesos vinculados y otras fichas relacionadas (`relatedIds`), permitiendo saltar directamente al suceso.
3. **Filtros transversales y accesibilidad por teclado**:
   - Búsqueda libre, filtro de lectura (`all` | `unread` | `read`), filtro por categoría temática y filtro por juego/expansión.
   - Tecla `Escape` para cerrar el modal activo respetando la pila (Ficha sobre Crónica) y flechas `ArrowLeft` / `ArrowRight` para navegar entre sucesos en el Tomo de Crónica.
4. **Integridad de esquemas de datos**:
   - `EVENTS`: `{ id, eraId, dateLabel, yearNum, importance (1|2|3), isPortal?, title, categories[], expansionId, summary, details, characters[], factions[] }` ordenados siempre de menor a mayor `yearNum`.
   - `FICHAS`: `{ id, type ('character'|'place'|'faction'), name, aliases[], subtitle, meta, summary, details, relatedIds[] }`.
   - Al añadir lore nuevo, verifica que `eraId`, `expansionId`, `categories` y `relatedIds` apunten a identificadores existentes y que los nombres clave en `characters`/`factions` casen con `name` o `aliases` en `FICHAS`.

---

## Persistencia: `localStorage` + Firebase opcional

La aplicación sigue una estrategia **offline-first**:

- **`localStorage` como base garantizada**:
  - Mantén la clave **`cronicas_azeroth_read_ids_v1`** (array JSON con los `id` de eventos leídos) para conservar la compatibilidad con el progreso ya guardado por el usuario.
  - La app debe funcionar al 100% sin errores aunque Firebase no esté configurado o no haya red.
- **Sincronización dinámica con Firebase (Auth + Firestore)**:
  - Soportar configuración mediante variables de entorno en Vite (`VITE_FIREBASE_*`, documentadas en `.env.example` y nunca subiendo secretos privados) manteniendo compatibilidad con configuración inyectada en runtime (`__firebase_config`, `__app_id`, `__initial_auth_token`) si existiera.
  - Autenticar primero (token personalizado o `signInAnonymously`) y sincronizar en tiempo real (`onSnapshot` + `setDoc` con `{ merge: true }`) sobre la ruta de usuario `artifacts/{appId}/users/{uid}/reading_progress/cronicas_state` (`{ readEventIds, updatedAt }`).
  - Reflejar el estado en el indicador visual de sincronización (*Conectando...*, *Guardando...*, *Progreso guardado*, *Guardado localmente*).

---

## Identidad visual (Estética Warcraft)

Conserva siempre la dirección artística de códice épico oscuro de *World of Warcraft*:
- **Paleta**: Fondo oscuro `#0b0e14` (`--wow-bg`), paneles `#151922` (`--wow-panel`), acentos dorados `#d4af37` / `#f5d76e` (`--wow-gold*`), verde vil `#39ff14` (`--wow-fel`) exclusivo del Portal Oscuro / Año 0, esmeralda para progreso completado y celeste para filtros de expansión.
- **Tipografías**: `Cinzel Decorative` (títulos principales, Año 0 y capitulares de lectura), `Cinzel` (UI, insignias, botones y cabeceras) y `Crimson Pro` (narrativa y descripciones largas).
- **Diseño adaptable**: Experiencia fluida tanto en escritorio (lienzo panorámico + sidebar fijo) como en móvil (controles apilables e índice lateral tipo *drawer* con *backdrop*).

---

## Entorno de desarrollo

- **Sistema**: Windows con **PowerShell**. Usa rutas y comandos compatibles con Windows PowerShell (evita utilidades exclusivas de Bash/POSIX).
- **Ejecución con `pnpm`**: En entornos sandbox de Windows, si `pnpm install` o `pnpm add` requieren acceso de red/almacén global fuera del sandbox, ejecútalos con los permisos adecuados mientras mantienes `pnpm run` / `pnpm build` / `pnpm test` dentro del entorno estándar.
