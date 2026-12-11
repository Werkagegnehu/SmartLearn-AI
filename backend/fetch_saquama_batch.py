import urllib.request
import json

vids = ['ZQgb5gXWu7A', 'w6bZiHbUeKs', 'afF-KUnFWwA', 'WNhLQwDR_ho', 'AuthANQj1uo', 'h6YzAp8xIVQ', 'M15fSHhvYHA', '3zXfEO62BHw', 'E_8coIVaero', '9yOJq5PIEM4', 'oFjCf7kplYM', 'K1GLTHcWDYk', 'grmquBrVVJg', 'I9CqPDwAhPA', 'OgxiSUmbN3E', 'iz8ez9SP5EE', 'ZXKQdmSkars', 'ICtaSgKKUpA', '2qcsLz5DM_4', '8SkOTYtyQnk', 'D09o_5vfLrc', 'Uq_9rdb6Xs4', 'UGAt4QXZgHI', 'ZMMMJHo042o', 'XCbk0fWSC6U', 'VRAnHOJlP80', 'rSMfRDK3BAI', 'A_X7hHa2zX4', 'rAB1UPY2Aa8', 'ZJU2o0q6Lsk']

for vid in vids:
    url = f"https://www.youtube.com/oembed?url=https://www.youtube.com/watch?v={vid}&format=json"
    req = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0"})
    try:
        with urllib.request.urlopen(req) as resp:
            data = json.loads(resp.read().decode("utf-8"))
            print(f"{vid} | {data.get('title')}")
    except Exception as e:
        print(f"{vid} | Error: {e}")
