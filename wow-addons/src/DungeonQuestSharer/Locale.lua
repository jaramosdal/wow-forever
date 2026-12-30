local _, NS = ...

NS.L = {
    ADDON_NAME = "Dungeon Quest Sharer",
    ADDON_PREFIX_CHAT = "|cff33ccff[DQS]|r ",

    WINDOW_TITLE = "Misiones de mazmorra compartibles",
    BUTTON_REFRESH = "Refrescar",
    EMPTY_STATE = "Nadie en el grupo tiene una misión de mazmorra para compartir contigo.",
    SYNCING_STATE = "Sincronizando misiones del grupo...",
    NOT_IN_PARTY_STATE = "No estás en un grupo de mazmorra.",
    UNSYNCED_FOOTER = "%d compañero(s) sin este addon ni Questie detectado.",
    ALL_SYNCED_FOOTER = "Grupo sincronizado (%d compañero(s)).",
    TEST_MODE_FOOTER = "Modo simulación activo (paso %d/%d). Usa /dqs test para avanzar o /dqs test off para salir.",

    UNKNOWN_DUNGEON = "Mazmorra desconocida",
    QUEST_COUNT_FMT = "(%d)",
    HOLDERS_TOOLTIP_TITLE = "Compañeros con esta misión:",
    RIGHT_CLICK_HINT = "Clic derecho para solicitar esta misión",

    REQUEST_FROM_PLAYER = "Solicitar a %s",
    WHISPER_TEMPLATE_EN = 'Hi! Could you please share the dungeon quest "%s" with me? Thanks!',

    MSG_WHISPER_SENT = 'Solicitud enviada a %s para "%s".',
    MSG_WHISPER_PREVIEW = '[Simulación] Se enviaría susurro a %s: %s',
    MSG_WHISPER_COOLDOWN = "Espera %d s antes de volver a solicitar esta misión a %s.",
    MSG_NOT_IN_GROUP = "Ya no estás en un grupo de mazmorra.",
    MSG_PLAYER_LEFT = "%s ya no está en tu grupo.",
    MSG_REFRESHED = "Solicitando actualización de misiones al grupo...",

    CMD_HELP = "Comandos: /dqs (mostrar/ocultar) | /dqs refresh | /dqs test | /dqs test off",
}
