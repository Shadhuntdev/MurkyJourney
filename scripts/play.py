#!/usr/bin/env python3
"""
Plays MurkyJourney in a desktop window, without WoW: the addon's real engine,
renderer, sprites and sounds on a small mock of the WoW UI (scripts/play.lua).

    pip install lupa pygame
    python scripts/play.py              # Arcade
    python scripts/play.py --test       # a new zone every 10 targets, jumps in mid-air
    python scripts/play.py --pepe       # Arcade with Pepe
    python scripts/play.py --chapter 3  # a story chapter

Mouse: move and click. Space: pause. Esc: quit. R: restart, reading the .lua files
again, so a change in Core/Config.lua is tried without closing the window.

The buttons under the field (or their keys) change the mode and start a new game:
A Arcade, P Pepe, S story (again: next chapter; 1-9 and 0: that chapter), T test, H Horde,
L language (Spanish or English).

Menus, skins and the real fonts are not here: check those in the game.
"""
import argparse
import math
import os
import sys
from functools import lru_cache

try:
    import lupa.lua51 as lupa
    import pygame
except ImportError:
    sys.exit("Install the requirements first:  pip install lupa pygame")

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BAR = 26  # the score line over the field, and the buttons under it
WIDTH, HEIGHT = 580, 628  # the field (Core/Config.lua)
CHAPTERS = 10
BUTTONS = {key: pygame.Rect(i * WIDTH // 6 + 2, BAR + HEIGHT + 2, WIDTH // 6 - 4, BAR - 4)
           for i, key in enumerate("apsthl")}
SPANISH = {"caption": "R: reiniciar, Espacio: pausa, Esc: salir", "story": "Historia", "horde": "Horda",
           "language": "Español", "paused": "PAUSA", "gameover": "FIN - R: otra vez", "won": "¡META! - R: otra vez"}
ENGLISH = {"caption": "R: restart, Space: pause, Esc: quit", "story": "Story", "horde": "Horde",
           "language": "English", "paused": "PAUSED", "gameover": "THE END - R: again", "won": "GOAL! - R: again"}


def asset(path):
    """Interface\\AddOns\\MurkyJourney\\Assets\\x -> Assets/x"""
    return os.path.join(ROOT, "Assets", path.rsplit("\\", 1)[-1])


@lru_cache(None)
def image(path):
    return pygame.image.load(asset(path) + ".tga").convert_alpha().premul_alpha()


@lru_cache(None)
def font(size):
    return pygame.font.Font(None, size)


@lru_cache(None)
def sound(path):
    return pygame.mixer.Sound(asset(path))


@lru_cache(1024)
def sprite(path, crop, flip, degrees, w, h, tint):
    """A texture (None: solid color) ready to blit, with premultiplied alpha."""
    if path is None:
        out = pygame.Surface((w, h), pygame.SRCALPHA)
        out.fill((255, 255, 255, 255))
    else:
        out = image(path)
        if crop:
            tw, th = out.get_size()
            left, right, top, bottom = crop
            out = out.subsurface((round(left * tw), round(top * th),
                                  round((right - left) * tw), round((bottom - top) * th)))
        if degrees:
            size = out.get_rect()
            turned = pygame.transform.rotate(out, -degrees)
            out = pygame.Surface(size.size, pygame.SRCALPHA)
            out.blit(turned, turned.get_rect(center=size.center), special_flags=pygame.BLEND_PREMULTIPLIED)
        if flip:
            out = pygame.transform.flip(out, True, False)
        out = pygame.transform.smoothscale(out, (w, h))
    if tint != (255, 255, 255, 255):
        out.fill(tint, special_flags=pygame.BLEND_RGBA_MULT)
    return out


@lru_cache(256)
def label(text, size, color):
    face = font(round(size * 1.4))  # pygame's own font looks smaller than WoW's
    front, back = face.render(text, True, color), face.render(text, True, (0, 0, 0))
    out = pygame.Surface((front.get_width() + 2, front.get_height() + 2), pygame.SRCALPHA)
    for x, y in ((0, 0), (2, 0), (0, 2), (2, 2)):
        out.blit(back, (x, y))
    out.blit(front, (1, 1))
    return out


def turn(c):
    """Texcoords -> crop, flip, clockwise degrees (GameRenderer.lua's Turn, or left, right, top, bottom)."""
    if c[0] is None:
        return None, False, 0
    if c[4] is None:
        left, right, top, bottom = c[:4]
        return (min(left, right), max(left, right), top, bottom), left > right, 0
    s, k = c[2] - c[0], c[3] - c[1]  # upper left -> lower left corner
    flip = (c[4] - c[0]) * k - (c[5] - c[1]) * s < 0
    return None, flip, round(math.degrees(math.atan2(s, k))) % 360


def load(options, field):
    """A new game drawn on the field surface."""
    lua = lupa.LuaRuntime(unpack_returned_tuples=True)
    height = field.get_height()

    def draw_texture(path, add, x, y, w, h, r, g, b, a, *coords):
        w, h = round(w), round(h)
        if w < 1 or h < 1:
            return
        a = min(max(a, 0), 1)
        tint = tuple(round(255 * v) for v in (r * a, g * a, b * a, a))
        img = sprite(path, *turn(coords), w, h, tint)
        field.blit(img, (round(x - w / 2), round(height - y - h / 2)),
                   special_flags=pygame.BLEND_RGB_ADD if add else pygame.BLEND_PREMULTIPLIED)

    def draw_text(text, size, x, y, r, g, b, a):
        img = label(text, size, tuple(round(255 * v) for v in (r, g, b)))
        img.set_alpha(round(255 * min(max(a, 0), 1)))
        field.blit(img, img.get_rect(center=(round(x), round(height - y))))

    def play_sound(path, _channel=None):
        if pygame.mixer.get_init():  # (no audio device: play without sound)
            sound(path).play()

    host = lua.table(drawTexture=draw_texture, drawText=draw_text, playSound=play_sound,
                     textSize=lambda text, size: label(text, size, (255, 255, 255)).get_size())
    chunk = lua.eval('assert(loadfile("scripts/play.lua"))')
    return chunk(lua.table_from(options), host)


def choose(options, key):
    """Changes the options as a key or its button says. False if it is not one of them."""
    if key == "a":
        options.update(pepe=False, chapter=None)
    elif key == "p":
        options.update(pepe=True, chapter=None)
    elif key == "s":
        options.update(pepe=False, chapter=(options["chapter"] or 0) % CHAPTERS + 1)
    elif key in tuple("1234567890"):
        options.update(pepe=False, chapter=int(key) or CHAPTERS)
    elif key == "t":
        options["test"] = not options["test"]
    elif key == "h":
        options["horde"] = not options["horde"]
    elif key == "l":
        options["english"] = not options["english"]
    else:
        return False
    return True


def words(options):
    return ENGLISH if options["english"] else SPANISH


def draw_buttons(screen, options):
    w = words(options)
    chapter = options["chapter"]
    names = {
        "a": ("A: Arcade", not options["pepe"] and not chapter),
        "p": ("P: Pepe", options["pepe"]),
        "s": (f"S: {w['story']} {chapter or ''}", chapter),
        "t": ("T: Test", options["test"]),
        "h": (f"H: {w['horde']}", options["horde"]),
        "l": (f"L: {w['language']}", False),
    }
    for key, (name, on) in names.items():
        rect = BUTTONS[key]
        pygame.draw.rect(screen, (150, 95, 20) if on else (44, 52, 74), rect, border_radius=5)
        text = label(name, 13, (255, 235, 170) if on else (185, 192, 210))
        screen.blit(text, text.get_rect(center=rect.center))


def main():
    parser = argparse.ArgumentParser(description="Plays MurkyJourney without WoW.")
    parser.add_argument("--test", action="store_true", help="a new zone every 10 targets, jumps in mid-air")
    parser.add_argument("--horde", action="store_true", help="the Horde's route")
    parser.add_argument("--english", action="store_true", help="in English instead of Spanish")
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--pepe", action="store_true", help="Arcade with Pepe along")
    mode.add_argument("--chapter", type=int, choices=range(1, CHAPTERS + 1), metavar="1-10", help="a story chapter")
    options = vars(parser.parse_args())

    os.chdir(ROOT)
    pygame.init()
    screen = pygame.display.set_mode((WIDTH, HEIGHT + 2 * BAR), pygame.SCALED | pygame.RESIZABLE, vsync=1)
    field = screen.subsurface((0, BAR, WIDTH, HEIGHT))
    game = load(options, field)
    clock = pygame.time.Clock()
    while True:
        elapsed = clock.tick(120) / 1000
        for event in pygame.event.get():
            if event.type == pygame.QUIT or event.type == pygame.KEYDOWN and event.key == pygame.K_ESCAPE:
                return
            key = None
            if event.type == pygame.KEYDOWN:
                key = event.unicode.lower()
                if key == " ":
                    game.TogglePause()
            elif event.type == pygame.MOUSEBUTTONDOWN and event.button == 1:
                key = next((k for k, rect in BUTTONS.items() if rect.collidepoint(event.pos)), None)
                if not key:
                    game.Click()
            if key and (key == "r" or choose(options, key)):
                game = load(options, field)
        pygame.display.set_caption("MurkyJourney - " + words(options)["caption"])
        screen.fill((16, 20, 32))
        game.Frame(elapsed, pygame.mouse.get_pos()[0])
        status, state = game.Status()
        hint = words(options).get(state)
        text = label(status + ("   " + hint if hint else ""), 14, (255, 220, 120))
        screen.blit(text, text.get_rect(center=(WIDTH // 2, BAR // 2)))
        draw_buttons(screen, options)
        pygame.display.flip()


if __name__ == "__main__":
    main()
