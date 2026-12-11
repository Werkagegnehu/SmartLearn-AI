import urllib.request

redirects = [
    'AUZIYQExY4rRuLyZuePRkg5r0IUm2tzv-rA8qu34Hj2XgdtF7iP7ttc9zMxEI0op0OafhNVl_h9E7OpDarYOiOJJ5ooLH_nqx6rbcQ1tKMoYjN2VLfAT427zxMwAO0W7RoB3B2Xl',
    'AUZIYQGvUqJRppZZy--Vazf9L-KWWc0q3Imbv2CENbiAAf7Dp7wDh3IWnufgct10OHpEOu_NUcslC9QsTThj05GUHroItmhsKecW2Q4krTKV2f20O6neHddZR8G8W53k03W_HJ9u'
]

for r in redirects:
    url = f"https://vertexaisearch.cloud.google.com/grounding-api-redirect/{r}"
    req = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0"})
    try:
        with urllib.request.urlopen(req) as resp:
            print("URL:", resp.geturl())
    except Exception as e:
        print("Error:", e)
