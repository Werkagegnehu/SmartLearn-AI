import urllib.request
import json

vids = ['afF-KUnFWwA', 'mykr3CJJtek', 'HREWXO2nch4', 'v3454RY27hU', 'f4q6HX4Xna0', 'ehTWIAIQFVg']
for vid in vids:
    url = f"https://www.youtube.com/oembed?url=https://www.youtube.com/watch?v={vid}&format=json"
    req = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0"})
    try:
        with urllib.request.urlopen(req) as resp:
            data = json.loads(resp.read().decode("utf-8"))
            print(f"{vid} | {data.get('author_name')} | {data.get('title')}")
    except Exception as e:
        print(f"{vid} | Error: {e}")
