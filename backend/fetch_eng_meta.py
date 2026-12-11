import urllib.request
import json

vids = ['Cbnw20GZ4Yo', 'z3s51fXufGU', '6Zqr7geN4GI', 'j4sy9J9HDKY', 'gY_dMVZajsU', 'bdKyXRrQu1w', 'mWOkpjq3XWQ', 'PxjWxHJMjH8', '-yVf89Ub8Dc']
for vid in vids:
    url = f"https://www.youtube.com/oembed?url=https://www.youtube.com/watch?v={vid}&format=json"
    req = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0"})
    try:
        with urllib.request.urlopen(req) as resp:
            data = json.loads(resp.read().decode("utf-8"))
            print(f"{vid} | {data.get('author_name')} | {data.get('title')}")
    except Exception as e:
        print(f"{vid} | Error: {e}")
