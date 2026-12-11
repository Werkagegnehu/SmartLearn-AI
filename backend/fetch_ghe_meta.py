import urllib.request
import json

vids = ['5P8IiF4q05Q', 'zXhcMvWKego', 'RsPytsoIJWY', 'ec-94NUuyyA', 'F9cetUivj_4', 'hUgbPGApuhw', 'ITKfq54Kyr8', 'm9zMZ_L4xwo']
for vid in vids:
    url = f"https://www.youtube.com/oembed?url=https://www.youtube.com/watch?v={vid}&format=json"
    req = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0"})
    try:
        with urllib.request.urlopen(req) as resp:
            data = json.loads(resp.read().decode("utf-8"))
            print(f"{vid} | {data.get('author_name')} | {data.get('title')}")
    except Exception as e:
        print(f"{vid} | Error: {e}")
