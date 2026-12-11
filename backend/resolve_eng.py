import urllib.request

redirects = [
    'AUZIYQFjBoYovMLoI6qkqr9lExxFP6EpIn5203zOoeKQF-5aMfgi2a6Mv3o-9z4-yFEdpgOU3J4FKiJJbW9YxU7acolp9O2vD38oYsEIlT7-B4Bg-iPWklspvLLT9Vq5FHZL2eM=',
    'AUZIYQGS4nwxGNSd4pfEUnrl6BjrfvsLIVEAuDgh21w0953tw4xG2v73lCEo3xv0Mm6hek9VMOWkt3h1IQfh6Ul2C1pmVx8dfsYRkH5YYJphLB9DxFZuK7KY9NtfglihTjd9QmA=',
    'AUZIYQHRMk58C9O_Xvpn5OX87MlDl8gbJi1LTXcCqeQHTdRavrnF1K8EjLSIOkzxwBbpe09TNVAZC4FAnE1lyEpUBtnQVz4wSjhW5mtRtC62OOJ2Ms3o5G2DzYL5cZF5txorl1M=',
    'AUZIYQGZstBEStPjfeIL8yMrrZtOxLQFmRBTQgQmmQXmxJQjM-KOHyIRVsBxc8xQ56izl_OV5v5BnQPXVGB1PxYollWUpQALhOxOvnRCK0v-4kIK9qS3QMVE3zG9AM_7-AbPYEk=',
    'AUZIYQFIH1lQR0gcnEV2eTi0hVxQ_113A8njeZpn4K7kYp8GR4MbmT7N3yF0wT0jsR7wBDgCAguc0vsPnnaNbP0lFHRmCuEiXbKosz2j6q2BgX_ZFpcCUWhygzDK2XZkqfXVzvA=',
    'AUZIYQE30NeEi9s874_Z2kcRrjVVrPX8GUCF9RgvNU8PAmkVsPp4RnNkC9byswbewONyi9dY_E8JSFYHq-2_l6m5IUvl1fraKGVkCbgbv-cuA1ilk0ezM4AJeycrsNIVFNvOtVI=',
    'AUZIYQFwBrS7jszzKY_VUwSJ2TiveTcOtuG1jRbi-UPmXUwVYfDbwdOj-geJIGXvZcs8gUOTCGih1lqSnuFE3kewvQUipP1Ds-dkgNQWmupVGEr_3oCVFhTgXIkUDEur8DxkNiE=',
    'AUZIYQGAxp0s_NUN64yFjGA01yJRM9ZgZr971tdlyUEYL2eqldUI7Ppg7w0CrwB6KeYSagO4F6Xw2pCMCVgXpJOr-W3Sg7fERlXZyYqLWhoU2q38eilfPZS2g3yY1XYgfT_6a8g=',
    'AUZIYQFPfMeArBhXcpAKgeP3c34yUtjKs5QgYGRpqUqxZLN9xvn2QsglcI0F7FzwMEfocV0xqBLbkPK5op5rgq_zPkmZRoNTo8GVdZB7z4esn_6SLONejV7AVEJSwfTx-j_U7zw='
]

for r in redirects:
    url = f"https://vertexaisearch.cloud.google.com/grounding-api-redirect/{r}"
    req = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0"})
    try:
        with urllib.request.urlopen(req) as resp:
            print("URL:", resp.geturl())
    except Exception as e:
        print("Error:", e)
