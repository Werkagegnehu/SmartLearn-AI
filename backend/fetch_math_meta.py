import urllib.request
import json

vids = ['cFNYV9f1bQQ', 'Wadh_X9cWDk', '3YusnaYMk5w', 'YEwB0mJnhmQ', 'mt7AQEwbffM', 'nHgc7cKlWcc', '0UbOhrjdOOc', 'XzNwMWvPOX4']
for vid in vids:
    url = f"https://www.youtube.com/oembed?url=https://www.youtube.com/watch?v={vid}&format=json"
    req = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0"})
    try:
        with urllib.request.urlopen(req) as resp:
            data = json.loads(resp.read().decode("utf-8"))
            print(f"{vid} | {data.get('author_name')} | {data.get('title')}")
    except Exception as e:
        print(f"{vid} | Error: {e}")
