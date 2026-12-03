"""Builds dist-artifact/page.html (content-only page for an artifact host) from dist-artifact/index.html."""
import re, sys, pathlib
root = pathlib.Path(__file__).parent / "dist-artifact"
html = (root / "index.html").read_text(encoding="utf-8")
style = re.search(r"<style>.*?</style>", html, re.S).group(0)
body = re.search(r"<body>(.*)</body>", html, re.S).group(1)
body = re.sub(r"<script[^>]*></script>", "", body)
page = (
    "<title>Living Core BLADE</title>\n"
    '<meta name="claude:viewport-fit-sides" content="cover">\n'
    + style + "\n" + body.strip() + "\n"
    + '<script type="module" src="app.js"></script>\n'
)
(root / "page.html").write_text(page, encoding="utf-8")
print("page.html", len(page), "bytes")

import base64
models = root / "assets" / "models"
for glb in models.glob("*.glb"):
    out = models / (glb.name + ".b64.txt")
    out.write_text(base64.b64encode(glb.read_bytes()).decode("ascii"), encoding="ascii")
    print(out.name, out.stat().st_size, "bytes")
