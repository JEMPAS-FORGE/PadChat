"""Download public test fixtures by immutable Git blob ID. Used only for offline tests."""
from pathlib import Path
import hashlib, json, base64, urllib.request, os
root=Path(__file__).resolve().parents[1]
out=Path(os.environ.get("PADCHAT_UI_FIXTURES",root/"UITestCache"))
out.mkdir(exist_ok=True,parents=True)
items=json.loads((root/"API/fields-tree.json").read_text())
items.extend([dict(file="HoldBindings.lua",sha="c33a2e2e58f8249131b70204b0480fa4fedcca84"),dict(file="Blizzard_PingUI.lua",sha="95008f1284208c614b68104a96515e5f323aaca0")])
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
