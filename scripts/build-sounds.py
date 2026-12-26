#!/usr/bin/env python3
"""
Exporta los efectos de sonido del juego a Assets/sound_*.ogg.

    set FFMPEG=ruta\\ffmpeg.exe      (si no esta en el PATH)
    set CHROME=ruta\\chrome.exe      (si no es la de siempre)
    python scripts/build-sounds.py
    python scripts/build-sounds.py pearl     # solo los que se nombran

Los sintetiza el codigo del trailer (Images/mockups/video-music.js, Web Audio)
en un Chrome sin ventana, que devuelve cada uno en WAV a este script; ffmpeg los
pasa a OGG, porque WoW no reproduce WAV con PlaySoundFile.
"""
import http.server
import os
import subprocess
import sys
import tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FFMPEG = os.environ.get("FFMPEG", "ffmpeg")
CHROME = os.environ.get("CHROME", r"C:\Program Files\Google\Chrome\Application\chrome.exe")

# nombre: (segundos, volumen maximo 0..1, codigo). Los objetivos suenan sin parar: cortos y bajos.
SOUNDS = {
    "jump": (0.6, 0.6, "s.boing(0,150,1000,.4);s.noise(0,.25,'lowpass',900,.7,.3)"),
    "whelp": (0.9, 0.6, "s.boing(0,250,900,.2);s.chirp(.02,1500,.2);s.chirp(.12,2100,.2);s.spark(.05,[84,91,96],.12)"),
    "feather": (1.0, 0.55, "s.boing(0,250,700,.18);s.spark(.05,[79,84,88,91],.17)"),
    "spend": (1.1, 0.65, "s.boing(0,190,1250,.42);s.whoosh(.02,.8,.2);s.spark(.02,[72,76,79,84,88,91,96],.1,.05)"),
    "pepe": (0.9, 0.55, "for(let t=0;t<.6;t+=.09)s.flap(t,.3);s.chirp(.1,2100,.2);s.chirp(.22,2500,.2)"),
    "fall": (0.9, 0.4, "s.osc('sine',1500,0,.85,s.env(0,.05,.8,.2,s.fx),220,.85)"),
    "crash": (1.1, 0.7, "s.boom(0,.8);s.noise(0,.2,'bandpass',900,.7,.4)"),
    "pearl": (1.4, 0.6, "s.spark(0,[79,84,88,91,96],.2,.07);s.box(84,.35,.15);s.box(91,.42,.15)"),
    "gameover": (0.9, 0.55, "s.gurgle(0,.3,250);s.gurgle(.32,.45,190)"),
    "chapter": (2.0, 0.65, "s.spark(0,[72,76,79,84,88,91,96],.2,.09);[72,76,79,84].forEach(m=>s.box(m,.75,.15))"),
}
for i, note in enumerate((72, 76, 79), 1):      # do, mi, sol, como en la subida del trailer
    SOUNDS["target%d" % i] = (0.3, 0.35, "s.osc('sine',s.hz(%d),0,.16,s.env(0,.002,.15,.3,s.fx,.15),s.hz(%d),.1)" % (note, note + 12))
if sys.argv[1:]:
    SOUNDS = {name: SOUNDS[name] for name in sys.argv[1:]}

PAGE = """<!doctype html><meta charset="utf-8"><script>%s
(async()=>{const all={%s};for(const [name,[dur,peak,play]] of Object.entries(all)){
 const b=await renderMusic(play,dur),l=b.getChannelData(0),r=b.getChannelData(1),fade=.08*b.sampleRate;let pk=0;
 for(let i=0;i<l.length;i++){l[i]=r[i]=(l[i]+r[i])/2*Math.min(1,(l.length-i)/fade);pk=Math.max(pk,Math.abs(l[i]))}
 for(let i=0;i<l.length;i++)l[i]=r[i]=l[i]*peak/pk;
 await fetch('/'+name,{method:'POST',body:wav(b)})}})()</script>"""


class Handler(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        with open(os.path.join(ROOT, "Images", "mockups", "video-music.js"), encoding="utf-8") as fh:
            js = fh.read()
        page = PAGE % (js, ",".join("%s:[%s,%s,s=>{%s}]" % (n, d, p, code) for n, (d, p, code) in SOUNDS.items()))
        self.reply(page.encode() if self.path == "/" else b"")

    def do_POST(self):
        name = self.path[1:]
        data = self.rfile.read(int(self.headers["Content-Length"]))
        if name not in SOUNDS:
            return self.send_error(404)
        out = os.path.join(ROOT, "Assets", "sound_%s.ogg" % name)
        subprocess.run([FFMPEG, "-y", "-v", "error", "-i", "-", "-af", "pan=mono|c0=c0", "-ar", "44100", "-c:a", "libvorbis", "-q:a", "4",
                        "-map_metadata", "-1", "-fflags", "+bitexact", "-flags:a", "+bitexact", out], input=data, check=True)
        self.server.pending.discard(name)
        self.reply(b"")
        print(os.path.relpath(out, ROOT), os.path.getsize(out), "bytes")

    def reply(self, body):
        self.send_response(200)
        self.send_header("Content-Type", "text/html; charset=utf-8")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def log_message(self, *args):
        pass


class Server(http.server.HTTPServer):
    timeout = 30

    def handle_timeout(self):
        raise SystemExit("Chrome no responde. Faltan: " + ", ".join(sorted(self.pending)))


def main():
    server = Server(("127.0.0.1", 0), Handler)
    server.pending = set(SOUNDS)
    with tempfile.TemporaryDirectory(ignore_cleanup_errors=True) as profile:
        chrome = subprocess.Popen([CHROME, "--headless", "--disable-gpu", "--no-first-run", "--user-data-dir=" + profile,
                                   "http://127.0.0.1:%d/" % server.server_port],
                                  stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        try:
            while server.pending:
                server.handle_request()
        finally:
            chrome.terminate()
            chrome.wait()


if __name__ == "__main__":
    main()
