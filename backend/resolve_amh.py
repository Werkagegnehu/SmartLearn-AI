import urllib.request

redirects = [
    'AUZIYQEG_GfEqgMR1r4s6gkPkFS3scfk8YE4Fc9P4l2isXarCIjssWOAULEbEDNmeapGBzkBEatccAl1oLV-kFS7gwzz7DLly4Cq6oRa3xHWWERwscndA8u9BiP_s5lOVMnKjeVz',
    'AUZIYQEvU5gGhp4ItOzF8t2O_hS4Hnrd9HdOyCLcoAlRZ-6vEyIdT91hXlDZiSVVD94t7uUpZFPGl6_9Q0L6U_YtEUxX2vY9qhbb3q__R4oajnImxVjOJlWzAojXQioj2FdTvius',
    'AUZIYQEpMvsFR5QDd8j2tIWSx-jL25ILEYmDeTqi-zcdv_L5mueqS7toIWtsXu-kh5JnCPn2Hd7xACgxX0Fxr5JqGC7cFLCDbu871K7VXaUrrezv7IBPxLJE-mwNSN2XIJAsuHDx'
]

for r in redirects:
    url = f"https://vertexaisearch.cloud.google.com/grounding-api-redirect/{r}"
    req = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0"})
    try:
        with urllib.request.urlopen(req) as resp:
            print("URL:", resp.geturl())
    except Exception as e:
        print("Error:", e)
