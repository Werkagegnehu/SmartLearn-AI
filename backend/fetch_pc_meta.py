import urllib.request
import json

vids = ['vzgTauoErd8', 'I-GLzdVUS3M', 'hj85H_15pow', 'm1Mepe9urLM', 'mQWifSbzHgM', 'pRZVFWR9btw', 'lZtqz1WyAsE', '4Ycq6QqRx0k', 'd47CXrVw6t8']
for vid in vids:
    url = f"https://www.youtube.com/oembed?url=https://www.youtube.com/watch?v={vid}&format=json"
    req = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0"})
    try:
        with urllib.request.urlopen(req) as resp:
            data = json.loads(resp.read().decode("utf-8"))
            print(f"{vid} | {data.get('author_name')} | {data.get('title')}")
    except Exception as e:
        print(f"{vid} | Error: {e}")
