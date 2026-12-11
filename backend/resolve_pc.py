import urllib.request

redirects = [
    'AUZIYQEJccaA9Nor8CQsbl9w2DxICZnJx8li4Q-vv25w8wkni5p0bLB1B4aQF8rFoG4fL98Lt_O2H59b8Bo11ZGO7x0J3rzj7u9JWHBoQLdmnbDmGHRZJ9tab-ZeDCbarkVMaJci',
    'AUZIYQHjOX7efLkBdmsk3PTC2K6bYQ_LkGMr0ojwKn9oPsFFZslvTDTlTDALYq5gssevRoYyitDIJyH5uVbs7ykVsr4D0sNq6ZHF-1C-v59U1kdzlbGDyiPejpr5iXS3ZUFnFsaK',
    'AUZIYQFCm2Mc7V6WZ2lUq5pePsng_KC7OGnMSJsBwck-RnbVodTrBU0LwFeK6OCbjqcq8Y02XMKcRMTMwupoGZAWV3GEP3v13M6sJ9GYjbwQUekVhK9WsEmiVKkB2V_uqG_8c7g2',
    'AUZIYQFJv3MxW8BOp_zxJja9otiBEp1D3xbGmEjMVdKOqA-w8S8Bb4MEqarxMI74NOVPCUKya-RDogS6VjkK_TJm7l8Uk1gXm-7AaeSxHbq-ceuAEbcG0DrtEUl6m5WaRZvrCSMn',
    'AUZIYQHWJ9tl4GIRSSuC3KAooTgBoS-KdloFYX5rFqPKCJCYfGYPRMeiaWO6bZEdqYO5ErVVVD-qOwFrA2hLvI3QT5IWr1kDHDbFVZJvm9_n_MiyVd6d271i-hRHdFcUtXwnFaq4',
    'AUZIYQHyyFlcVDz3ODWgyMflVYfTV5S4SYBrTT4IKn_nqkjx_iLf90dMovI79GysjYCjuaoN9a_Cjam_krXHYmhs750y5NZcOEvkcu1IIiqxm9rz68cyNZMxYcDxEtpv-EyGIAHh',
    'AUZIYQE66Nc7Tc9NBm3-XRx1yFNZYuz7xQyfe0Y5pdp0gZOJ9KcXhws6P1kVtvKZd6dd54ECvAZ1n0tZBMuZi8Qs3kDoTVu81pe1f3C-hEzcmBssF13KY-PB2eV0sSaWWPhOzvEY',
    'AUZIYQGdfQCo9ly5SkXaWTE-IU0h6X2N9s_ce7K6rcFjMAznoT0lUoSgDGYjSH0SXeij6uGM1aQASN6TX_JpicTuoofGt00AjPQ8WMJwCGRD65SoBmaObyNWJetiCgCjInuyfukG',
    'AUZIYQHv_12TkF1H4Gdb9-cbIaW3SkbMA-SEfOUOBOjMTPbPRDUM9TWOna2hqhaZCaciRJ8UXjYHnCWd7iqqx4har8awF8UGK35haedw_EPVPoRVYmxHdzAXATVK8knza1UElB3I'
]

for r in redirects:
    url = f"https://vertexaisearch.cloud.google.com/grounding-api-redirect/{r}"
    req = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0"})
    try:
        with urllib.request.urlopen(req) as resp:
            print("URL:", resp.geturl())
    except Exception as e:
        print("Error:", e)
