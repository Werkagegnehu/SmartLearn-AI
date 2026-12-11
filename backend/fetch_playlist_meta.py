import urllib.request
import json

vids = ['jxMCGqGusyw', 'eJpIck8TcvM', '_w-kB0CrjSM', 'kFo0LioAO6A', '6HFltFVeQyM', '2mTpmfEiCsA', '8mzvgvyH7Ls', 'DUQeFyLGwKs', '2rXxPMDL68A', 'JKW8cRt19G8', '9OzZl-G7dtE', 'SroSQVlaTGQ', 'RclmrJFn1TA', 'luw-3Z_CeD4']
for vid in vids:
    url = f"https://www.youtube.com/oembed?url=https://www.youtube.com/watch?v={vid}&format=json"
    req = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0"})
    try:
        with urllib.request.urlopen(req) as resp:
            data = json.loads(resp.read().decode("utf-8"))
            print(f"{vid} | {data.get('author_name')} | {data.get('title')}")
    except Exception as e:
        print(f"{vid} | Error: {e}")
