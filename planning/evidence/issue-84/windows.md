# Issue #84 — Evidências sintéticas Windows

Base da candidata: PR #82, `990ca4a185f9d65a45c223f9f2d33daf78599a16`. Godot `4.7.2.stable.official.ed1daf0bf`. Cada caso foi executado com `APPDATA` e `LOCALAPPDATA` temporários. O par escritor/leitor compartilhou uma única raiz sintética em dois processos consecutivos.

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File game/tests/episodic_windows.ps1 -Godot '<Godot console.exe>'
powershell -NoProfile -ExecutionPolicy Bypass -File game/tests/episodic_windows.ps1 -Godot '<Godot console.exe>' -Mode Benchmark
```

| Caso executado | Resultado |
| --- | --- |
| Importação e cena nova | Código 0. A fixture confirmou os caminhos de armazenamento V1 dentro do perfil exclusivo e ambos os buffers vazios antes do primeiro tick. |
| Recusas de perfil | Marcador Launcher, `LOCALAPPDATA` incoerente e junction no diretório de memória retornaram código 2 intencional. Nenhum JSON na área recusada nem arquivo no destino da junction. |
| `events` | PASS. Flores interrompidas somente para Acácia. Companhia recusada e, após aceite de outro convite, interrompida para os dois. Terminais repetidos e ticks de aproximação sem duplicata. FIFO reteve as ordens 7–38 com descarte previsível. |
| `choices` | PASS. No mesmo contexto, o score da argola de Acácia passou de 0,588 a 0,568 e a escolha mudou para flores, com pesos V1 fixos. Contribuição individual, decaimento de −0,020 a zero, limiar, fadiga, cooldown e ordem de pedidos preservados. |
| `writer` | PASS. Uma conclusão de argola por personagem no caminho real, conclusão social compartilhada e conclusão floral com um reforço V1. 4/4 episódios em RAM ao fechar. |
| `reader` | PASS. Três principais V1 restaurados antes do primeiro tick com pesos e esperas verificados. Ambos os buffers e o contexto episódico reiniciaram em zero. |

## Comparação gráfica

Mesmo checkout, renderizador Compatibility OpenGL 3.3 e GTX 1650. Mesma janela de 480 × 270 sempre no topo, limite de 60 FPS, VSync desativado e perfil novo em cada execução. O roteiro alternou #82, candidata, candidata, #82. Foram 600 quadros de aquecimento e 360 medidos por execução. Quadro é o intervalo de relógio entre sinais `process_frame`; processo e física vêm dos monitores `Performance` do Godot.

| Cena | Quadro mediana / p95 (ms) | Processo mediana / p95 (ms) | Física mediana / p95 (ms) | Painel (px) |
| --- | ---: | ---: | ---: | ---: |
| #82, primeira | 16,666 / 16,735 | 5,389 / 6,447 | 0,969 / 2,004 | 262 × 161 |
| #84, primeira | 16,665 / 16,713 | 6,087 / 7,300 | 0,905 / 1,509 | 262 × 199 |
| #84, segunda | 16,666 / 16,831 | 6,405 / 7,344 | 0,845 / 1,749 | 262 × 199 |
| #82, segunda | 16,666 / 16,877 | 5,741 / 6,637 | 0,980 / 1,645 | 262 × 161 |

O p95 do processo subiu de 6,45–6,64 ms para 7,30–7,34 ms. Os tempos entre quadros ficaram próximos do limite de 60 FPS. A cena episódica passou na checagem da área ocupada pelo painel. As quatro amostras tiveram duas admissões de argola e nenhuma floral. A fixture `writer` cobre o caminho floral separadamente. O ensaio curto mede a carga da cena e do painel juntos. A atribuição individual do custo, FPS sem limite, avaliação visual humana, teste prolongado e dispositivos móveis ficaram fora da medição.

As execuções finais saíram sem erros Godot além das mensagens deliberadas nos três casos de recusa. A execução preliminar no sandbox reportou falha de leitura do repositório de certificados do Windows. O erro esteve ausente na execução final local com a permissão de execução aprovada.

O [OWNER_TEST](../../../game/pilot/episodic/OWNER_TEST.md) está pronto para revisão humana em perfil sintético, com limite de 30 FPS e duas sessões consecutivas.
