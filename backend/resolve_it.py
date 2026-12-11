import urllib.request

redirects = [
    'AUZIYQERxYg7yTk0x7Eq5TOKNkiYKhCPAg-71kaFOTcbIW35E-Wcnaal95cmiJAaCrSOkAEkY7qtGeorRu8Kn5ThBMNfVTeT75ku13OzxWZpu0gjsDQdjUrQCH3gpHCWDMyLKxd9',
    'AUZIYQF6It5tGEMByNMh0cwWENHOtFj57kl9COyLkIxaEkby3UbeBInkJXvwjasOgc-9MQQUNi6PbklPGeO977PqKw5o8DGBW_q18crcUTMCT2NmXaFebzwb4WqOKiGOnZcqSNHG',
    'AUZIYQFy8vV5XUpU20TlU8Fzc3qfIEiDFdJglDrzT7anGpHOr-454PTdpUJ1_hhkvUu-nJWm9yINmRxwdyBfABt2a6H1biimL-4o3eVQsqunS4NzmRNy1oAizMr7kd-hujWrpOEF',
    'AUZIYQFEnEHF-7ttKqNza5yb_Ps79nk_0OwKMW58GjqvqiTW8-tLnU0KNn2aC3-fRN_HCCCzg8_yaJYPOx55BttsSSom3mTJ12OzPDzU5sU4jFeRJ82DmQFexemQkQPd_IMxK06M'
]

for r in redirects:
    url = f"https://vertexaisearch.cloud.google.com/grounding-api-redirect/{r}"
    req = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0"})
    try:
        with urllib.request.urlopen(req) as resp:
            print("URL:", resp.geturl())
    except Exception as e:
        print("Error:", e)
