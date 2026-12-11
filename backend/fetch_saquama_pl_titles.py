import urllib.request
import re

pls = [
    'PLUf24gkZq8wIzl-JscLysiD9zpHZWsyZr',
    'PLUf24gkZq8wLri5tsllLLsdA7po3aRDdB',
    'PLUf24gkZq8wLMDjmOf2dgg2mmrhxszCuC',
    'PLUf24gkZq8wLEnHiXyoSvQ4wk0Yg4YcWU',
    'PLUf24gkZq8wKbDlJsMXcUbXRHhACs-2HR',
    'PLUf24gkZq8wJ2GEAlauDhOmjPkGZLakAW',
    'PLUf24gkZq8wLP98qfUuIaMONrLFJBGaKi',
    'PLUf24gkZq8wL4DE5kStNNZYRPLxoSJSnU',
    'PLUf24gkZq8wL7jVHsXLbCH8K-yxikAGUl',
    'PLUf24gkZq8wK1QTbPsWATUVH16S2b8O6S',
    'PLUf24gkZq8wJJhY0UX9Et6KbSfUhyZiq4',
    'PLUf24gkZq8wKIN08qE4_F-83iQb7HqduP',
    'PLUf24gkZq8wKgBJZ5TaiDEE7NAGULfHJE',
    'PLUf24gkZq8wI5MlMvrpvgofmXOFn2_2kK',
    'PLUf24gkZq8wLENfLHT8gee1Cui3kWXlw-',
    'PLUf24gkZq8wLwMtJVst-2WxL1GDSkJ4GF',
    'PLUf24gkZq8wJzP_H5rq6GS1tcQu61xlR3'
]

for pl in pls:
    url = f"https://www.youtube.com/playlist?list={pl}"
    req = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0 (Windows NT 10.0; Win64; x64)"})
    try:
        with urllib.request.urlopen(req) as resp:
            html = resp.read().decode("utf-8", errors="ignore")
            title_match = re.search(r'<title>(.*?)</title>', html)
            vids = re.findall(r'"videoId":"([0-9A-Za-z_-]{11})"', html)
            unique_vids = list(dict.fromkeys(vids))
            title = title_match.group(1).replace(" - YouTube", "") if title_match else "Unknown"
            print(f"{pl} | {title} | {len(unique_vids)} videos")
    except Exception as e:
        print(f"{pl} | Error: {e}")
