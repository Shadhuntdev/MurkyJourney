# AGENTS.md — MurkyJourney

Instrucciones para agentes de IA (Claude, Codex, etc.) que trabajen en este repositorio.

## Qué es

Minijuego arcade para World of Warcraft: Murky, un pequeño murloc, sube rebotando en objetivos (por ahora círculos blancos), controlado solo con el ratón. Soporta **Retail (Midnight)** y **WoW Forever** (1.60.1, interfaz 16001). Los clientes Classic se detectan pero no están declarados ni probados (ver `COMPATIBILITY.md`).

## Reglas

1. **El núcleo no usa la API de WoW.** Todo `Core/` es Lua 5.1 puro, sin globales del juego (ni `GetTime`, ni `CreateFrame`, ni `time`). Lo que dependa del cliente va en `Compatibility/` o `UI/`.
2. **Compatibilidad.** No llames a APIs que no existan en todos los clientes objetivo sin comprobarlas antes (`if obj.Method then`). Añade el wrapper en `Compatibility/API.lua` y documenta el fallback en `COMPATIBILITY.md`.
3. **Rendimiento.** Un único `OnUpdate` (el de la ventana). No crees frames, texturas ni tablas por frame durante la partida: usa los pools del renderer y las listas libres de los managers. `tests/addon_test.lua` comprueba que no se crean objetos mientras se juega.
4. **Física con paso fijo.** Los cambios de gameplay van en `Core/Config.lua`. Mantén la garantía de alcanzabilidad (`PlatformManager.MaxGap` y `PlatformManager.HorizontalReach`) y la regla de que cada rebote llega al segundo objetivo y nunca al tercero (`Engine:BounceSpeed`). El salto extra con una pluma de Pepe es la excepción: es igual al del primer clic.
5. **Sin protección ni automatización.** No toques frames de Blizzard ni funciones protegidas, y no actúes sobre el personaje. Únicas excepciones aprobadas: los post-hooks de solo lectura `hooksecurefunc("TakeTaxiNode")` (`API.HookTakeTaxi`, la ruta elegida) y `hooksecurefunc("TaxiRequestEarlyLanding")` (`API.HookEarlyLanding`, bajarse en la siguiente parada). No añadas otros hooks sin aprobación.
6. **Recursos originales.** Los sprites se generan con `scripts/build-assets.py`. No añadas arte extraído del juego ni de otros juegos.
7. **Pruebas.** Ejecuta `python scripts/run-tests.py` tras cada cambio. No afirmes que algo se probó en WoW si no fue así: indícalo como pendiente en `COMPATIBILITY.md`.
8. **CHANGELOG y versionado.** Igual que en TooltipExtraData: Keep a Changelog bajo `## [Unreleased]` y SemVer. Al publicar, actualiza `## Version` en `MurkyJourney.toc` y pon la fecha de la versión en `News.lua`. Todo cambio que el jugador note se anota también en `News.lua`, en inglés y español y sin nada técnico (es la ventana de novedades).
9. **Textos.** Toda cadena visible va en `Locales.lua` (inglés y español), salvo las novedades de cada versión, que van en `News.lua`.
10. **Skins.** Todo widget visible se dibuja con `UI/Widgets.lua` y se registra en `Skins.Register`: un cambio de skin solo cambia texturas y colores, nunca crea objetos. Los colores van en las paletas de `UI/Skins.lua` y el arte de los marcos en `scripts/ui-skins.py`.
11. **Compartir.** `Social/Social.lua` solo envía la mejor partida, valida todo lo recibido con `Core/Leaderboard.lua`, no envía en combate y respeta `db.share`. No añadas datos personales al mensaje.
12. **Modo de pruebas.** La opción de pruebas (Opciones → AddOns) se ve en las copias directas a las carpetas de WoW (`scripts/deploy.ps1`) y nunca en un release oficial, donde además queda apagada. Todo lo que sea solo para pruebas depende de `MJ.TESTING`, que se define entre `--@debug@` y `--@end-debug@`.
13. **El progreso se conserva.** Un cambio de versión no borra puntuaciones, historia ni opciones de los jugadores, salvo que el dueño del proyecto lo pida de forma explícita.

## Estructura

Ver la sección "Project layout" de `README.md`.
