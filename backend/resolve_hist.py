import urllib.request

redirects = [
    'AUZIYQEmvHt3P_VBR8x_U2ePwxZEqBBZLgz6Ay2o5XxEcfNa3vkCrqrkBoxOAF01hgbaW410gU93nRDb-gJY5if_TOSjgT624ByShEqmtcvj9bqAB61HaLw9S0oV0mwDuBhaDF7n',
    'AUZIYQFXouULsCDS2lM18fsiE8ExpyhPPzA4l31KRYVyheRw9odlcMwhh4gijpVgTgryYmyAqzZ2ga5cSKISJBZ6nmS-GISW1IygdDraLbbAfeEa4sb_AzYyT5BRne_yb_fGywwO',
    'AUZIYQFN24Wl6jKOQbJWUcOnaAiko6Bm4Wf2BhMnco3IwyEpnRwcNHDGkitcjOLgH7ZlYTwLva1lVx4HDk5en1WpmZTJrb5ddsdD7DGB1kw45Gw9-Mz46Gr-KQsG4yvxN527uubf',
    'AUZIYQF9nRnQxn6_gVMDHWzNVq6nvMwsNnHxAW9R7uM4-z2gHUtNM3yWHidV48L30qkErCgbnZEDaVIdZMz64NAm2pJL_5GV4_Q1xmNCQSkmn60lw1lhVVsG04XqhDIIFQRtUnnW',
    'AUZIYQHRYGAEvfF_meBAkxzzOFId5XRsmixbzVwnKeWDnE3hFgMU31_Ax1IFw-dGwPvyi8eAQtK_GXD3S5czJGox82QuugljdlDfJFCIrefijfpGxjsjIGB2ZqJ6IoesoHo6KVH8',
    'AUZIYQEnfbkipxtUhTQKNylJR3m1XtZBwY6aMJhb5dPH983FXA4xw340xfjxYI_rcNUdgD3pNTQJI4eH3igcerTK8ayD3J2v3hB1BjY-J4y88jbKNvUAJUSxmcKasYXp-oj2Fkp5',
    'AUZIYQF6XBWUmaqy-EIFOrm8ncAowhq49m4d2rO1GYflFnXTM88mYATa2w5cB4OnXpSQ3xpCCFOTkHU87QuO3A_JMsItnIGfvHS9lM8oSm-9A3sXjqN9igW2Jjn5bcy3Ay164kC2',
    'AUZIYQGSJWqORg1wa3s0bwZU0Kdr9NqWh0X_nyQsH5RRlMOyby2vqg6fMv8RsTIRm40XCwtWs8zSVS3wOrEH453RLsVyhLq2JWJJRRTriWfL0jF99CD6avZUuBM9KtTy03zgTdmY'
]

for r in redirects:
    url = f"https://vertexaisearch.cloud.google.com/grounding-api-redirect/{r}"
    req = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0"})
    try:
        with urllib.request.urlopen(req) as resp:
            print("URL:", resp.geturl())
    except Exception as e:
        print("Error:", e)
