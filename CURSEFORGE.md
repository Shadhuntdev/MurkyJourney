# Proyecto en CurseForge: textos para crearlo

Todo lo necesario para llenar el formulario de **Create Project** en la consola de autores de CurseForge (<https://authors.curseforge.com>). Los textos para pegar van en inglés, porque es el idioma de la mayoría de los usuarios de CurseForge. Al final hay una versión en español de la descripción, por si quieres agregarla.

> **Importante antes de publicar:** el addon todavía no se ha probado dentro del cliente de WoW (ver `COMPATIBILITY.md`). Prueba una partida completa en Retail antes de subir el primer archivo, y toma ahí las capturas de pantalla.

---

## 1. Datos básicos

| Campo | Valor |
|---|---|
| Game | World of Warcraft |
| Project type | Addons |
| Project name | `Murky's Journey` |
| Slug (URL) | `murkys-journey` → `https://www.curseforge.com/wow/addons/murkys-journey` |
| Main category | Minigames |
| Additional categories | Miscellaneous |
| License | MIT License |
| Logo / avatar | `Images/logo.png` (512×512 PNG; CurseForge pide al menos 400×400) |
| Allow comments | Sí |

**Nombre:** el nombre visible es `Murky's Journey`. La carpeta del addon y el TOC siguen siendo `MurkyJourney` (el slug y el nombre visible pueden ser distintos al nombre de la carpeta).

## 2. Enlaces

| Campo | URL |
|---|---|
| Source code | `https://github.com/Shadhuntdev/MurkyJourney` |
| Issues | `https://github.com/Shadhuntdev/MurkyJourney/issues` |
| Wiki | (vacío) |
| Donation | Tipo **Ko-fi**, valor `shadhunt` (si pide la URL completa: `https://ko-fi.com/shadhunt`) |

## 3. Summary (resumen corto)

Aparece en las listas y en los resultados de búsqueda. Corto y sin formato:

```
Arcade minigame: guide Murky the baby murloc up through the classic leveling zones by bouncing on targets, using only your mouse.
```

## 4. Description (descripción)

Pega esto en el editor de descripción (cambia el editor a **Markdown** si lo ofrece):

```markdown
# Murky's Journey

**A small arcade minigame inside World of Warcraft.** Guide Murky, a jumpy baby murloc, as high as you can, bouncing from target to target through the classic leveling zones, using only your mouse.

Perfect for queue times, flight paths, or waiting for the raid to fill.

<span><iframe src="https://www.youtube.com/embed/skIWrYEKGFA" width="560" height="314" allowfullscreen="allowfullscreen"></iframe></span>

**[Watch the trailer on YouTube](https://www.youtube.com/watch?v=skIWrYEKGFA)**

## How to play

- Type **/murky** to open the game and pick **Story** or **Arcade**. **Continue Game** picks a paused run back up, and **High Scores** shows your 10 best games.
- **Click** the field to make the first jump.
- Move the **mouse** left and right: Murky runs and follows your cursor. No keys needed.
- Touch a **target** to bounce higher. Each target is worth more than the last (10, 20, 30… points).
- Every bounce is just enough to reach the second target above, so you can skip one, but never two.
- Catch a **whelp** (a baby dragon flying across the sky) to **double your points**.
- Fill up your points to earn **pearls**: the first takes a million points, and each one costs a bit more.
- Miss the targets and Murky falls all the way back to the ground. Game over!
- The higher you climb, the smaller, farther apart and wobblier the targets get.
- Every 50 targets you reach a new **zone**. Your faction picks the route: Elwynn Forest, Westfall and Duskwood for the Alliance, Durotar, The Barrens and Thousand Needles for the Horde, then Stranglethorn Vale, Tanaris, Un'Goro Crater, Burning Steppes, Winterspring, the Eastern Plaguelands and Onyxia's Lair.

## Features

- **Story mode:** Murky's friend Pepe, a little red bird, fell asleep on the wrong head and ended up in Onyxia's Lair. Climb ten zones, one per chapter, following his feathers. Free him and he rides along in Arcade: he **saves you from one fall** in each run, and drops a **feather** every 200 targets that you can spend on an **extra jump** (click in mid-air).
- **Arcade:** climb without end and beat your record.
- Mouse-only controls: smooth, easy to learn, hard to master.
- Original cartoon-style art: Murky, Pepe, whelps and 13 zones, from the meadows of Elwynn to Onyxia's Lair.
- **High Scores with three tabs:** your 10 best games (with the zone you reached), and the best game of each **guildmate** and **friend** who also runs Murky's Journey, ranked, yours included. A player's alts count as one.
- **Sidebar** beside the field with your record and the top 15 of each list. Fold it away with the arrow in the title bar.
- **5 skins:** Alliance Blue, Horde Red, Arcane Violet, Classic and Black Dragon Scale, the prize for finishing the story. You start with your faction's.
- **Options:** skin, window size (50% to 150%), minimap button and sharing.
- **Original sound effects**, at the volume of the game's own effects. Turn them off in Options → AddOns → Murky's Journey.
- **Minimap button:** click to open or close the game, drag to move it around the minimap.
- Your scores are saved per account. The game pauses on its own when you hide the window or enter combat.
- Lightweight: a single update loop and no garbage created while playing.
- Safe: it does not touch Blizzard frames, protected functions or your character.
- English and Spanish.

## Sharing with your guild and friends

Only your **best game** is shared: score, height, zone, class and date, with the addon version and a random id that groups your characters into one row. It goes out as hidden addon messages (never in chat) to your guild and to your character and Battle.net friends who also run the addon. You can also send it any time with the **Share Score** button in the main menu. Nothing is sent during combat. You only see records from your current guildmates and from people on your friends lists, and every record received is checked.

Don't want to share? Turn it off in **Options**, or with `/murky share guild off` and `/murky share friends off`. Then nothing is sent or kept.

## Commands

| Command | Action |
|---|---|
| `/murky` or `/murkyjourney` | Open or close the game |
| `/murky show` / `/murky hide` | Open / close |
| `/murky scale 0.8` | Window scale (0.5 – 1.5) |
| `/murky scores` | Show the High Scores |
| `/murky options` | Open the Options |
| `/murky skin alliance` | Change the skin (`alliance`, `horde`, `violet`, `dragon`, `classic`) |
| `/murky share guild off` | Stop or start sharing (`guild` or `friends`, `on` or `off`) |
| `/murky minimap` | Show or hide the minimap button |
| `/murky center` | Move the window back to the center |
| `/murky changelog` | Show what's new in the last versions |
| `/murky resetrecord` | Delete your record and High Scores |
| `/murky resetstory` | Start the story from the beginning |

On Retail the game is also in the **AddOns menu on the minimap** (addon compartment).

## Compatibility

- **Retail** (Midnight)
- **WoW Forever** (1.60)

Classic clients are not supported yet.

## Feedback

Found a bug or have an idea? Open an issue on [GitHub](https://github.com/Shadhuntdev/MurkyJourney/issues).

## AI disclaimer

This addon was made with heavy use of AI (Claude). It wrote most of the code and the scripts that generate the art and sound effects, and it helped with the trailer and this description. The idea, the design decisions and the in-game testing are the author's. No art was taken from the game or from other games, and the full source is on [GitHub](https://github.com/Shadhuntdev/MurkyJourney).

## Support

Murky's Journey is free and always will be. If you enjoy it, you can buy me a coffee on [Ko-fi](https://ko-fi.com/shadhunt). Thank you!

---

*Murky, murlocs, whelps and World of Warcraft are trademarks of Blizzard Entertainment, Inc. This is a fan-made addon, not made, endorsed or supported by Blizzard. All the art in this addon is original.*
```

## 5. Imágenes

| Uso | Archivo | Nota |
|---|---|---|
| Logo / avatar del proyecto | `Images/logo.png` | Listo. |
| Capturas (Images del proyecto) | *pendiente* | Tómalas dentro del juego (pantalla de inicio, en pleno salto con un whelp, pantalla de resultados). `Images/gameplay_simulated.png` no es una captura real del cliente: no la subas como si lo fuera. |

## 6. Después de crear el proyecto: conectar la publicación automática

1. ✅ Project ID: **1885840**. Ya está en el TOC, debajo de `## X-Website`:
   ```
   ## X-Curse-Project-ID: 1885840
   ```
2. (Hecho) El packager lee ese ID para saber a qué proyecto subir el archivo.
3. En CurseForge, crea un token en **Account → API Tokens** (<https://authors.curseforge.com/account/api-tokens>).
4. En GitHub, en el repositorio: **Settings → Secrets and variables → Actions → New repository secret**, nombre `CF_API_KEY`, valor: el token.
5. Para publicar una versión: actualiza `## Version` en el TOC, mueve las notas de `## [Unreleased]` del CHANGELOG a la nueva versión, haz commit y sube un tag:
   ```
   git tag v0.1.0
   git push origin v0.1.0
   ```
   El workflow `.github/workflows/release.yml` empaqueta el addon (sin los archivos de desarrollo, según `.pkgmeta`), crea la release en GitHub y sube el zip a CurseForge con el CHANGELOG como notas.

**Tipo de versión:** el packager marca el archivo como *alpha* o *beta* si el tag lo dice (`v0.1.0-beta`, `v0.1.0-alpha`). Para el primer archivo, mientras no se haya probado en el juego, conviene `v0.1.0-beta`.

---

## Anexo: descripción en español (opcional)

CurseForge no tiene descripciones por idioma; si quieres, agrégala al final de la descripción en inglés.

```markdown
## En español

**Un pequeño minijuego arcade dentro de World of Warcraft.** Guía a Murky, un pequeño murloc saltarín, lo más alto posible, rebotando de objetivo en objetivo por las zonas clásicas de subida de nivel, solo con el ratón.

- Escribe **/murky** para abrir el juego y pulsa **Nueva partida**. **Continuar partida** retoma una partida en pausa y **Mejores puntuaciones** muestra tus 10 mejores partidas.
- Haz **click** en el campo para el primer salto.
- Mueve el **ratón** a izquierda y derecha: Murky corre siguiendo el cursor.
- Toca un **objetivo** para rebotar más alto; cada uno vale más que el anterior.
- Atrapa un **dragoncito** que cruza el cielo para **duplicar tu puntuación**.
- Si fallas los objetivos, Murky cae hasta el suelo y termina la partida.
- Cuando rescatas a **Pepe** en el modo historia, te acompaña en Arcade: te salva de una caída por partida y deja una **pluma** cada 200 objetivos, que puedes gastar en un **salto extra** (clic en el aire).
- Cada 50 objetivos llegas a una **zona** nueva, según tu facción: Bosque de Elwynn o Durotar al principio, hasta Cuna del Invierno y las Tierras de la Peste del Este.

Tu récord y tus 10 mejores partidas (con la zona a la que llegaste) se guardan por cuenta. El marcador tiene tres pestañas: las tuyas, y la mejor partida de cada compañero de **hermandad** y de cada **amigo** que también usa el addon. Hay una barra lateral con tu récord y los mejores de cada lista, 5 skins, un botón en el minimapa y una pantalla de **Opciones** (skin, tamaño de la ventana, botón del minimapa y compartir). El juego está en inglés y en español.

**Qué se comparte:** solo tu mejor partida (puntuación, altura, zona, clase y fecha, con la versión del addon y un identificador aleatorio que agrupa tus personajes en una fila), como mensajes ocultos de addon (nunca en el chat), con tu hermandad y tus amigos que usan el addon. Nada se envía en combate. Puedes desactivarlo en Opciones o con `/murky share guild off` y `/murky share friends off`.

El addon es gratis. Si te gusta, puedes apoyarlo en [Ko-fi](https://ko-fi.com/shadhunt).

**Aviso sobre IA:** este addon se hizo con mucho uso de IA (Claude). Escribió la mayor parte del código y los scripts que generan el arte y los efectos de sonido, y ayudó con el tráiler y esta descripción. La idea, las decisiones de diseño y las pruebas en el juego son del autor. No se tomó arte del juego ni de otros juegos, y el código completo está en [GitHub](https://github.com/Shadhuntdev/MurkyJourney).
```
