import urllib.request

redirects = [
    'AUZIYQGhNR5UhF-qBUoXsOY1YlaFX-nuFIJC3x3ok0fs-4OMaaGF47YNDcDaO-DAHvipKo3-Sv30JaXMH5y0PJ-hExt37nUGKrux99NCQLn2VaNmo3dn1rbyIouApPdYKVjAPhka',
    'AUZIYQHAijW_fA4PJpv7kv7-fCgmz1YLd4OXltUbUiHvK0LnS1xmu3TsAmPZN63Hvc8-t02h-iBjkqp_FMLqyScVLbE0p2gNDpLCc_SLMynDbbvZnrU-oiKerYwcvRm45MXsTuBX',
    'AUZIYQG1Xip6psQMf8MnUKqqDcG23twTJfUn71n63DiZ5kuDmYhiP1IytSqaxDBTXef-xHrdZosMMQqtCjYI-kbGzmNRDl47iIFsFnJKAr4bgBuae0cOF3NA19kdrYgOKZKJGbhD',
    'AUZIYQHhlDn8MnsYphpMANu2GAJMaiUbqoWOIGrNsiGtFaNaMR6Oa1Nv2V95ifveDBLmHWWuW-qdgbXIYGnYXyi0jTk8cpttqLBR0n0LF9PhvHYfPX3sOYPGm-jEXC-SooDGzfJY',
    'AUZIYQHaD24ihNeL0oxoi3F6Ot9XH8V7cBUGsYCqhYS76QVfvGU72vyapnmiFbKBIesgCoOQhPklJDveJ6xG6wtpPAcSulizW4xeiHKbStBR_tsNzkyLo2b4jAD5SSD7kJMdcxKG',
    'AUZIYQFGI1Qcrvfliba4fHobrZQ5_MgdAl-QHzwg91CHgOSvLL0Bo3EEax-jSTS-KbTLb7H_u1Woa3Ekp0s2-EpZN-_RjJNxay0oNGTzzEtAm8GbrKtsC5vFKMksKrIOa3YxdSR4',
    'AUZIYQFNCjrRUb2IDafgSiwVkhdMrEheELE2FViYpz3HPLTiS8nndLPSxLO0k--Ers6e6uno2oL0s8gLDA_AZbMVaY1HbTDh-uT2lxsZicFkgDOir5ti4vE3DeN_Qu1brsO_tg6X',
    'AUZIYQEWhnXvVvnHlZ0fxjmJQafrAm__74jYO5jKlqj377e1BrGcOBqZSoBCbv8rRLv5tbh8bYPWDs8dtbY9C0z0NlMLuKkgDGOEOdM_kEa9ZePIXUoLgH3g2q8k4Qs-IWunkJEE'
]

for r in redirects:
    url = f"https://vertexaisearch.cloud.google.com/grounding-api-redirect/{r}"
    req = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0"})
    try:
        with urllib.request.urlopen(req) as resp:
            print("URL:", resp.geturl())
    except Exception as e:
        print("Error:", e)
