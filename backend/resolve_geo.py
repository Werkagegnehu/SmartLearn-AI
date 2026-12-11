import urllib.request

redirects = [
    'AUZIYQHxzGZBU_vmN0wlCKJvZu8pWiQAlyeQbcnzElpqLbpbD_rDUOm80SUBBKzNHoonUCu1MRb-5IqShkHN7gR5vfANfUo2TCGtQvDUInKhFblsH6YUPs_QTbeCks156p5ohXA=',
    'AUZIYQECd-XN220aQgx_2I1T5z7naW1gLGbptEE9r6znq8Tu4fJkHU_XVmZuWKioL_dkQXWTc3KCpTcTRk8EledSasxmQY1AFSUQxc-mRQNH8vCQ3INFwdU_slr45XunMvSzQ2Y=',
    'AUZIYQFCP0idUQqBpP9hhpeT57-0jceKjFnNWm8eSciWbu7TceiANO2vrfkfjYU8BhZxzf45_2_8mbAxNYm-_fbqS_JLqfr628ed1wyC4XlYMAiveeXEUS1yvV37WncMyRAZiT8=',
    'AUZIYQGvnkBu_IwKMBpbaSjpFImoKs2gtHdZpFtH594RXEvk7S4QOn3N-xedgZ7_coB2dxe-jrErSWyubVr2lCGs0bklnmhmYyprt2u3Nh10JM8V92fsNUAa6ELPtqR12KIKu8k=',
    'AUZIYQHreFYlO_GTzQ6fdcXy9SBiGrJMNE-nbeSM-7D4ccmg71gjYnu6ci6Hl8NTyJ32G16EtxfXXdVjJchz-447I2sCV7_-FO54CRxfyVXi6gRbi92tDybuCM85GKNv6BEQBEs=',
    'AUZIYQHmu4eJqDB8NCW11_BpaZH6ka_zYl3xqOf0epuEZt1t5zODeBLuqr9z7ppjGGA_tgE0BrgjGK2WqhIqWj-aD6L3Jcinx9gvQfgDGYXbSjLa2JyyoV7DXmNitUT1gsys62M=',
    'AUZIYQG8dNDcDV2bfxlAOi5CV4clbO12xmpne4R8ePHORJGQzHHKGTcixW15p_ZToSybpLL7iZXduXhYl1-Q4ZLuc_eVMeawIbDXvNdRZN2NmUtWQWVQhuUx3lGXBthjdI4EiXA=',
    'AUZIYQGaxZ-_wi3PcTPp9guBCikEzvn64nNr0Hwz-89_5LKEu8JV3svmFtEPoVL3_sVMVU1aow9_ZXkN7ZWnMDD2I4PlzIl0Y7KwOxmOh8Sr4vHbCoz7kkawIRc8X4HcMhJ2m_w='
]

for r in redirects:
    url = f"https://vertexaisearch.cloud.google.com/grounding-api-redirect/{r}"
    req = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0"})
    try:
        with urllib.request.urlopen(req) as resp:
            print("URL:", resp.geturl())
    except Exception as e:
        print("Error:", e)
