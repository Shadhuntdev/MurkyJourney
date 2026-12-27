--[[
  MurkyJourney - News.lua

  What the "What's new" window shows (UI/NewsScreen.lua): for each version, newest
  first, what a player notices while playing, in English and Spanish. Nothing technical;
  the full list of changes is CHANGELOG.md. Only the last three versions are shown.
  The next version goes on top, with no date until it is released.
  tests/addon_test.lua checks that the TOC's version is here, dated and in both languages.
]]
local _, MJ = ...

MJ.News = {
  {
    version = "1.1.1", date = "2026-12-27",
    en = {
      "Share ETA now works on routes you fly for the first time: your group gets the approximate time.",
    },
    es = {
      "Avisar ETA ya funciona en las rutas que vuelas por primera vez: tu grupo recibe el tiempo aproximado.",
    },
  },
  {
    version = "1.1.0", date = "2026-12-25",
    en = {
      "Pearls! Fill up your points to earn one. The first takes a million points, and each one costs a bit more.",
      "A whelp now doubles the points toward your next pearl, not your whole score.",
      "Your best scores were converted to pearls and keep their order.",
      "Very high scores now show up in your guild and friends lists.",
      "High Scores, Options and the story map now fill the whole window.",
      "This window tells you what's new after each update. Open it again from Options.",
    },
    es = {
      "¡Perlas! Junta puntos para ganar una. La primera cuesta un millón de puntos y cada una, un poco más.",
      "Un dragoncito ahora duplica los puntos para tu próxima perla, no toda tu puntuación.",
      "Tus mejores puntuaciones se convirtieron en perlas y conservan su orden.",
      "Las puntuaciones muy altas ya aparecen en las listas de tu hermandad y tus amigos.",
      "Mejores puntuaciones, Opciones y el mapa de la historia ahora ocupan toda la ventana.",
      "Esta ventana te cuenta las novedades tras cada actualización. Puedes volver a abrirla desde Opciones.",
    },
  },
  {
    version = "1.0.2", date = "2026-12-25",
    en = {
      "Big scores are shortened everywhere, so they no longer run off the window.",
      "The zone name no longer shows behind the titles of the menus.",
    },
    es = {
      "Las puntuaciones altas se abrevian en todas partes y ya no se salen de la ventana.",
      "El nombre de la zona ya no se ve detrás de los títulos de los menús.",
    },
  },
  {
    version = "1.0.1", date = "2026-12-24",
    en = {
      "Everyone starts from zero in the final version. From now on, updates keep your progress.",
      "Your guild and friends lists only take games played on the final version.",
    },
    es = {
      "Todos empiezan de cero en la versión final. Desde ahora, las actualizaciones conservan tu progreso.",
      "Las listas de tu hermandad y tus amigos solo aceptan partidas de la versión final.",
    },
  },
}
