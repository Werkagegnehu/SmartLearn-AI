import urllib.request

redirects = [
    'AUZIYQHib7FM5zoTApdyxs8qrsXGdCAJKRmK82_MGPoCIxnllszeU_cPIlYy8DNXN5K9EGnuq9FeT1dqa7JFVbCo88uMRq-UhKu1q_diBy-ZLXAUTy7-_U1PalbrQrZzQrNX0JQ8',
    'AUZIYQETKKGa1MqpgkFYwQMrNjj3C8LCzCpeOdjTpmhWQoGVcmI3Wzp_jdF_rloB8v3f8BwSESGvuvitCqyVIGymj1kAjxaRVrawg84kP5iQjOunu_cOegRaaLc0MIRtjuikJJsz',
    'AUZIYQECcJwAW1kK3559DaGhzy73GS-Ev1rqpPGXuiWy3XqGcueg2Ga04lELfI7J99LSrqUVMOPvrHWvOLi7GyVRK4LYD0zWKhNsAIVU2LXJ-KKLwiUd8aUVOybGAl0pq8ctkLtq',
    'AUZIYQEBvcbflYNhibTPuRc5QVjlUAFuRZLCwrxRXKlB9KyABIWPmoXos6jUY3jE23qGzADW76n7n8tQPG32vpQSEaktoaXMA4UwEN5XDWJEFKr5aAl8Bycq4xzsuLgXLTx0h1tc',
    'AUZIYQFllmC-tPRp32h98OlX2XVGjjspAMlUz91_zLmg4Aox1oSXy1wettgyYugIDP2k28o_W9Y_Zdo4sD4ajtrph9Egi0H4r1BvIPnwNvDxLYXjW3IV4RuT5fG_Sn1S6w8XZhaK',
    'AUZIYQGmB2LphmDIuTeieUSAIZPmKR-sdSk2157Vg9_SH7fttDM98Q0WQfdzJ6yXMn5E7HXIASkxXjwiWXwZQpVxi4r4q06Km1f79-GkvOikdXXEPqnszGZGyLaxKXWgnFNItzF4',
    'AUZIYQFcJj9ilYe-e9B6bx6UfJT8SxdmI-Pafda5BWAtQIT0v2gCh6NDfpaeMpztmWYAcu8N5aak8WkFJwjE5xzsbuj3h_ASkjtoJj7PbftW7aybDbVjTBUG9kj3FDAeJcvkZlzB',
    'AUZIYQEbux6TATqtas7fowW2_u_T81p4JD5oudd6iQ1YjbO09al7mlgutE86PeUkeNKmwNjRj1OP3Y2xK0sGZkBDDRhf4kWBfPC6ucVpwDS1GDnxJfg4KbUmDPwrMAY7a5s_rU0V'
]

for r in redirects:
    url = f"https://vertexaisearch.cloud.google.com/grounding-api-redirect/{r}"
    req = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0"})
    try:
        with urllib.request.urlopen(req) as resp:
            print("URL:", resp.geturl())
    except Exception as e:
        print("Error:", e)
