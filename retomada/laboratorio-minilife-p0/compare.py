import json
from test_lab import CASES
from lab import resolve, baseline_proxy, prompt

for name, c, d in CASES + [("resposta inválida", CASES[1][1], {"action":"accept"})]:
    outcome=resolve(c,json.dumps(d))
    print(json.dumps({"scenario":name,"baseline_style_proxy":baseline_proxy(c),
                      "experimental":outcome,"prompt_chars":len(prompt(c)),
                      "source":"synthetic_fixture"},ensure_ascii=False))

