"""Download public test fixtures by immutable Git blob ID. Used only for offline tests."""
from pathlib import Path
import hashlib, json, base64, urllib.request, os
root=Path(__file__).resolve().parents[1]
out=root/'API'
items=json.loads((out/'test-pins.json').read_text())
for item in items:
 p=out/item["file"]
 assert p.resolve().parent==out.resolve()
 if p.is_file():data=p.read_bytes()
 else:
  url="https://api.github.com/repos/Gethe/wow-ui-source/git/blobs/"+item["sha"]
  with urllib.request.urlopen(url, timeout=45) as response:data=base64.b64decode(json.load(response)["content"])
 digest=hashlib.sha1(("blob %d"%len(data)).encode()+bytes(1)+data).hexdigest()
 if digest!=item["sha"]:raise RuntimeError("Fixture hash mismatch "+p.name)
 if not p.exists():p.write_bytes(data)
 print("Verified",p.name)
