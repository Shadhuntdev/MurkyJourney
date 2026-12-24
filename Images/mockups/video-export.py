"""Sirve Images/mockups/ y recibe de video.html el video (H.264) y el sonido; los une en un MP4.

    set FFMPEG=ruta\\ffmpeg.exe
    python Images/mockups/video-export.py      y en la pagina, con la consola:  await exportVideo('es')
"""
import http.server
import os
import re
import subprocess

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "video-final")
FFMPEG = os.environ.get("FFMPEG", "ffmpeg")
ORIGIN = "http://127.0.0.1:8791"


class Handler(http.server.SimpleHTTPRequestHandler):
    def do_POST(self):
        m = re.fullmatch(r"/save/(es|en)\.(h264|wav|png)", self.path)
        if not m or self.headers.get("Origin") != ORIGIN:
            return self.send_error(403)
        os.makedirs(OUT, exist_ok=True)
        lang, ext = m.groups()
        with open(os.path.join(OUT, "miniatura-%s.png" % lang if ext == "png" else lang + "." + ext), "wb") as fh:
            fh.write(self.rfile.read(int(self.headers["Content-Length"])))
        log = "ok"
        if ext == "h264":      # el sonido llega antes
            v, a = (os.path.join(OUT, lang + e) for e in (".h264", ".wav"))
            p = subprocess.run([FFMPEG, "-y", "-v", "warning", "-framerate", "60", "-i", v, "-i", a, "-c:v", "libx264", "-preset", "fast", "-crf", "17", "-pix_fmt", "yuv420p", "-c:a", "aac",
                                "-b:a", "256k", "-movflags", "+faststart", os.path.join(OUT, "MurkysJourney-trailer-%s.mp4" % lang)],
                               capture_output=True, text=True)
            log = "%d %s" % (p.returncode, p.stderr[-1500:])
            if p.returncode == 0:
                os.remove(v)
                os.remove(a)
        self.send_response(200)
        self.end_headers()
        self.wfile.write(log.encode())


os.chdir(HERE)
http.server.ThreadingHTTPServer(("127.0.0.1", 8791), Handler).serve_forever()
