import urllib.request

redirects = [
    'AUZIYQEbp-trZD4fzdo2c5s_07LMZqo0tFilUGm2kwZol6AP7g7GDt39OP3LhYz0atQId1AyR_sI2WMmWixPB7KZc7yO9Ty4770tLJxWRj8MpGZ57sVe8gDqzTEOuwnRbQs=',
    'AUZIYQEUGxJdJ1IKKdIi9nr6JGvNsFNeKQj8hPWwGXRKV6AnpIdiFyGav75BXnfPSYvTF9Xa1QH1TfB4JRu75Lhxra0LowLr2a2eZGgptgEhCLF9f3hugPkZENEYLtrbdr8dLV3L',
    'AUZIYQGpEgsr6lWJs3p23XxTq5ANO6e_lPxK89G2bilri1lEYuuZEfBH3wd0ljrJg-DQ3vxCDdhOB1dCmEKC80UNqxk8LtSgyTgJmvF1vIRYooo0OxWy0ZFkLVB8GaR-nCdDN54D',
    'AUZIYQFqodWiIhNUYbrMdUI8gu2wrFRLM-HfvzA-XgKSVaCw1mcvTtGPaxdPpSnh1bHb-1SYok8fhRq9DFqLlLttyOrJU0Nx0YOORlzfwyz2d5JCtNOBq_BhOvO9zXyiDLATLHly',
    'AUZIYQFDCaKkPWfuYkMQ8uLzuizCJKmP3o_f0HrfGCbs9nuiqxw0cqJKB_whySsbmXxSjELXjJgcGzsoMR9IEu_S2hv6tsA-pMxtsBorMzMK3Ttjsaw_hPfs2-IeWzgNDbfePtAh',
    'AUZIYQGhvPDH3zramETsuD_Q2Kcdr_snt2xfvDoNP--P5IH-z9yzyJHDvwlCs4Xprlea2iMxTzQGkd9RKiicXe7MbYgrX_pggc1ssPPiPQZ9dB3DHlqKAph9B8LnWSGVokjleGGA'
]

for r in redirects:
    url = f"https://vertexaisearch.cloud.google.com/grounding-api-redirect/{r}"
    req = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0"})
    try:
        with urllib.request.urlopen(req) as resp:
            print("URL:", resp.geturl())
    except Exception as e:
        print("Error:", e)
