import urllib.request

redirects = [
    'AUZIYQHaX4-bs3wA5lc5-F351Z8ZtelBE_TnAG--zRjZz20mlaKEwQmvVzJoOjP6WDtMjyJTKJbz4JuiWMkYvxM6TlT4BnOfrtkenj-To1ONOgm9BG2__lNt3hcYHvFjp9mLb9E-',
    'AUZIYQHlP4QnkUoXkhhd8rADGUY56PNKl4ECr2Yvtc9KDwIEn4mMgbnjfCrbGTJYBu3H0mblVIBUFukxuJ1frbcAaxqnTUkZGxha1GuMvko9FUZfb4uNoAeVl6aXIK3XKdxfGjMU',
    'AUZIYQFDcf8bM3lvTNttLahG58R0IZ8D0k3VYKRX00PBZYaPsjjTpGa-mFGszXHA9RdBDe3D09wZeXzS8FvbBV877CfQ5kB8AkI7cylfA8hnFDkckj95aWQVulwyz-kRMyXEEvIG',
    'AUZIYQECMdeJq6gnkLHMuJFUnvhy3isYdllj7l9hejB3ysXwwd8mR9AfVTgzPGZ1SRb2RM2IlnO8ix4UruTTKeAcnCWgevsyH1DyC-NQviCH3KYg356nK8x3VpIrwCad2elhU3CE'
]

for r in redirects:
    url = f"https://vertexaisearch.cloud.google.com/grounding-api-redirect/{r}"
    req = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0"})
    try:
        with urllib.request.urlopen(req) as resp:
            print("URL:", resp.geturl())
    except Exception as e:
        print("Error:", e)
