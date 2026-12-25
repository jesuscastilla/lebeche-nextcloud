#!/usr/bin/env python3
"""Auto-repara directivas custom de Nginx Reverse Proxy en DSM (nube notify_push,
office WebSocket Upgrade y signaling spreed_ws) cuando DSM regenera los *.w3conf.
Invocado cada 5 min desde /usr/local/bin/nextcloud-watchdog.sh.
"""
import glob, subprocess

changed = False
for fn in glob.glob("/usr/local/etc/nginx/sites-available/*.w3conf"):
    txt = open(fn).read()
    if "corrientelebeche.es" not in txt:
        continue
    blocks = txt.split("server {")
    out = [blocks[0]]
    file_changed = False
    for b in blocks[1:]:
        head = b.split("location")[0]
        if "nube.corrientelebeche.es" in head and "notify_push.conf" not in b:
            b = b.replace("location / {", "include /usr/local/etc/nginx/notify_push.conf;\n\n    location / {", 1)
            file_changed = True
            print(f"[fix-rp] Injected notify_push.conf in {fn}")
        if "signaling.corrientelebeche.es" in head and "spreed_ws.conf" not in b:
            b = b.replace("location / {", "include /usr/local/etc/nginx/spreed_ws.conf;\n\n    location / {", 1)
            file_changed = True
            print(f"[fix-rp] Injected spreed_ws.conf in {fn}")
        if "office.corrientelebeche.es" in head and "http_upgrade" not in b:
            b = b.replace(
                "proxy_http_version 1.1;",
                "proxy_http_version 1.1;\n        proxy_set_header Upgrade $http_upgrade;\n        proxy_set_header Connection \"upgrade\";",
                1,
            )
            file_changed = True
            print(f"[fix-rp] Injected Upgrade headers for office in {fn}")
        out.append(b)
    if file_changed:
        open(fn, "w").write("server {".join(out))
        changed = True

if changed:
    if subprocess.call(["/usr/bin/nginx", "-t"]) == 0:
        subprocess.call(["/usr/bin/nginx", "-s", "reload"])
        print("[fix-rp] Nginx reloaded OK")
