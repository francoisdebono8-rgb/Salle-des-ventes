"""Prépare l'export web pour une page claude.ai (artefact).

Seuls des types web standard y sont servis, et 32 Mo par fichier : on compresse le
.wasm, puis on embarque .pck et .wasm.gz en base64 dans deux .js, et on intercepte
fetch() pour les rendre à Godot.

Usage : godot --headless --path . --export-release "Web" builds/web/index.html
        python3 tools/web_embed.py builds/web builds/web_artifact
"""
import base64, gzip, re, shutil, sys
from pathlib import Path

src, dst = Path(sys.argv[1]), Path(sys.argv[2])
if dst.exists():
    shutil.rmtree(dst)
dst.mkdir(parents=True)
for f in src.iterdir():
    if f.suffix in (".js", ".png") or f.name == "index.html":
        shutil.copy(f, dst / f.name)
(dst / "pck.js").write_text('window.__SDV_PCK="' + base64.b64encode((src / "index.pck").read_bytes()).decode() + '";')
gz = gzip.compress((src / "index.wasm").read_bytes(), 9)
(dst / "wasmgz.js").write_text('window.__SDV_WASMGZ="' + base64.b64encode(gz).decode() + '";')
shim = """<script src="pck.js"></script>
<script src="wasmgz.js"></script>
<script>
(function () {
  const b64 = (s) => Uint8Array.from(atob(s), (c) => c.charCodeAt(0));
  const realFetch = window.fetch.bind(window);
  window.fetch = async function (input, init) {
    const url = (typeof input === 'string' ? input : input.url).split('?')[0];
    if (url.endsWith('index.wasm')) {
      const body = new Blob([b64(window.__SDV_WASMGZ)]).stream().pipeThrough(new DecompressionStream('gzip'));
      return new Response(body, { status: 200, headers: { 'Content-Type': 'application/wasm' } });
    }
    if (url.endsWith('index.pck')) {
      return new Response(b64(window.__SDV_PCK), { status: 200, headers: { 'Content-Type': 'application/octet-stream' } });
    }
    return realFetch(input, init);
  };
})();
</script>
"""
html = (dst / "index.html").read_text()
html = html.replace('<script src="index.js"></script>', shim + '<script src="index.js"></script>', 1)
html = re.sub(r"<title>.*?</title>", "<title>La Salle des ventes</title>", html, count=1)
(dst / "index.html").write_text(html)
print("OK :", sorted(p.name for p in dst.iterdir()))
