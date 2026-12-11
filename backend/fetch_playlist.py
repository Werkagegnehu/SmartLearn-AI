import urllib.request
import re

url = "https://www.youtube.com/playlist?list=PLJrkRkyVP9RFbTO0WiuDruClbJI5RZI-G"
req = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0 (Windows NT 10.0; Win64; x64)"})
try:
    with urllib.request.urlopen(req) as resp:
        html = resp.read().decode("utf-8", errors="ignore")
        pattern = re.compile(r'"videoId":"([0-9A-Za-z_-]{11})"')
        video_ids = pattern.findall(html)
        unique_ids = list(dict.fromkeys(video_ids))
        print("Found video IDs in playlist:", len(unique_ids))
        print(unique_ids[:15])
except Exception as e:
    print("Error:", e)
