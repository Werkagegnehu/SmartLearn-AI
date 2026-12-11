import urllib.request
import re

url = "https://www.youtube.com/@Saquama/playlists"
req = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0 (Windows NT 10.0; Win64; x64)"})
try:
    with urllib.request.urlopen(req) as resp:
        html = resp.read().decode("utf-8", errors="ignore")
        pattern = re.compile(r'"playlistId":"([0-9A-Za-z_-]{10,})"')
        pl_ids = pattern.findall(html)
        unique_pls = list(dict.fromkeys(pl_ids))
        print("Found playlists in Saquama:", len(unique_pls))
        print(unique_pls[:20])
except Exception as e:
    print("Error:", e)
