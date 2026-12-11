import urllib.request

redirects = [
    'AUZIYQHQCjbUASeFbNt-p8ryfHYkZ282M0m6XRVOgHhO_Hx1YiVTGjr5VNfP8sP1cn1adSiGiEEr8nlS5-g0z_DbrlpjXKT308RqA8vgHstwrsWm3hQ36Vxv_9V7Tn9cxoG746HO',
    'AUZIYQFuTg1lwwWJHoi4vCg-0vQg7JUHDIQiyySRkO_yAbNXy87uEe2z9dXcHJLo-tUKlFW3rcR91TZr5lXhliQqcIFU2fpsDHUr8Ni2CoC18ttd8aQwA2YM9uCLHLlJUzmvB2TN',
    'AUZIYQGzbYjYMnS_3XNwbBfjV34TqKTht4JETW6665BkpXmrq2YxVFuW5qcfjKv178-sKKvyezeNpAVtBp6Vcl4ln67uAZxjW3aOn8w7CKxcMrpzyV5cECDC1QPWxouvbjd61_OF',
    'AUZIYQH6hwZc3JcTTAO4MYvwyY6BYF9tYobSnc8YNlO5gENWCqdgwroMJByKsfQ5LMk68QLaxAj8CVnuQtSLeVPIHZVbj1wBZT2_i22DQdA-u8rn1i1MnmDj7aErT_DznDc5Z48k',
    'AUZIYQFc5U07ufdxLNByyUDiSuyxWfgYZwWGMdXHp_PMRj5WxB1wsd3nWHrPMbHuqFOzpu24UB67opg8bzYf1Zreiv1g0qYoBZtUuFVr-HKICNoYgTY_IbIcPyAKsVQDMsMsiIJO',
    'AUZIYQH_EWqFYVs68HQmrELsrnG7qq9c3NqtvmNAq0txiQJVJFP1lh4T_e2YiIqEcVNWnOY-7fziaf1d47YGtx5TS5-3jooHZEGloNq59B02tgz1uboKI8iwPVZuKWuRFcTqCca0',
    'AUZIYQEqp4rzONN12rpL4qyDggoFTxjZYZVlhwGcjNtFKvReLu2W_yHXWLJSBnHm5axSdub1MLnfpIf6IM_9TknsLtR0DcMK3Scu8NCxcQYXX2Y0Uuy-PNUn4OypsAMso6CL2I5t',
    'AUZIYQG29bC631yjMbf7G0MiMb2-Hjr5bvtkzxbyaceYnnp7zuXasH8w4kJmQzu-5xQE7GpK68tvXeAXUuGlDVdlDiigWAMiMy7B5KlvilGQfNY4xh_wikBgfmky2-S_feMWvZny'
]

for r in redirects:
    url = f"https://vertexaisearch.cloud.google.com/grounding-api-redirect/{r}"
    req = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0"})
    try:
        with urllib.request.urlopen(req) as resp:
            print("URL:", resp.geturl())
    except Exception as e:
        print("Error:", e)
