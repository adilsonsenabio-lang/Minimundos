# Laboratório da dupla · Issue #44

## OWNER_TEST

1. No Godot 4.7.2, abra `game/project.godot` desta branch e aguarde a importação local.
2. Abra `res://pilot/lab/lab.tscn` e pressione F6. Observe a dupla por cerca de 40 segundos. Acácia começa mais cansada e Favo mais curioso. O primeiro descanso de Acácia dura cerca de 12 segundos.
3. Acompanhe as duas linhas de diagnóstico. Elas mostram a ação atual, a necessidade no instante da escolha e a utilidade atribuída pelo seletor. Observe ambos voltarem a explorar e a descansar.
4. Pare com F8. Para comparar, abra `res://pilot/pilot.tscn` e pressione F6.

A cena herda a ilha e os atores do piloto. Cada ID possui necessidades, memória de ações concluídas e seletor próprios. A exploração propõe um ponto visível da clareira. O descanso acontece na posição válida atual e dura de 4 a 14 segundos conforme o cansaço. O movimento e a recuperação de colisões usam o controlador físico do piloto.

Os quatro módulos em `res://ai/` vêm do PR #24 em `851a71d`. As necessidades avançam por tick de física. A memória dura uma execução. Persistência e teste em Android físico ficam pendentes.

## Verificação headless

Na raiz da worktree, após a importação, execute:

```sh
godot --headless --path game --fixed-fps 60 --script res://tests/lab_smoke.gd
godot --headless --path game --fixed-fps 60 --script res://tests/pilot_smoke.gd
```

Ambos retornaram PASS no Windows com Godot 4.7.2. O primeiro exercita inclusive as notificações de suspensão e retomada no desktop. O motor registrou falha ao ler o repositório de certificados raiz do Windows no ambiente de teste.
