# OWNER_TEST Windows — aprendizagem ambiental da argola (#67)

A cena `res://pilot/ring/ring_learning.tscn` herda a brincadeira V2. O painel mostra companhia e memória V1 na parte superior e, na seção Argola, os pesos ambientais de Acácia e Favo, o último resultado de cada ator e o motivo da aprendizagem.

## Abrir com perfil sintético

Execute o bloco a partir da raiz do worktree `.worktrees/issue-67`. Ajuste o caminho do executável local. O bloco abre duas sessões sucessivas com o mesmo perfil temporário e grava um log para cada uma. Feche a primeira janela para iniciar a segunda.

```powershell
$godot = 'C:\caminho\Godot_v4.7.2-stable_win64_console.exe'
$profileDir = Join-Path $env:TEMP ('minimundos-issue67-owner-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $profileDir | Out-Null
$previousAppData = $env:APPDATA
try {
    $env:APPDATA = $profileDir
    & $godot --headless --path game --import --log-file (Join-Path $profileDir 'import.log')
    if ($LASTEXITCODE -ne 0) { throw 'Falha ao importar o piloto.' }
    foreach ($session in 1..2) {
        & $godot --path game --log-file (Join-Path $profileDir "owner-$session.log") res://pilot/ring/ring_learning.tscn
        if ($LASTEXITCODE -ne 0) { throw "Falha na sessão $session." }
    }
} finally {
    $env:APPDATA = $previousAppData
    Write-Output $profileDir
}
```

1. Na primeira janela, confira interesse ambiental 0,500 para Acácia e Favo. Observe uma visita espontânea. Depois da aproximação, deslizamento, acompanhamento e volta à rotina, o peso do participante sobe para 0,600 se for seu primeiro reforço. Confira o motivo e o peso do outro personagem.
2. Clique na borda colorida quando houver um personagem disponível. Repita os cliques durante a aproximação ou em movimento e confira que a visita em curso segue uma única vez. Uma primeira conclusão por clique, se aceita, leva o peso de 0,500 a 0,550.
3. Tente clicar durante descanso, companhia ou intervalo. Observe que os pesos só mudam após uma conclusão elegível. Outra conclusão do mesmo personagem dentro de 30 segundos ativos exibe o motivo do intervalo e conserva o peso.
4. Observe exploração, descanso e uma conclusão social. Antes de fechar, anote os pesos ambientais, os pesos sociais e as contagens de companhia. Aguarde a indicação de memória salva.
5. Na segunda janela, confira os pesos ambientais em 0,500, a indicação de memória carregada do arquivo principal e os valores sociais restaurados. Observe os números logo ao abrir, pois a sessão já está em andamento. Registre o que observou e quais itens ficaram pendentes.

Os saves desta verificação ficam sob o `APPDATA` temporário, no namespace `user://minilife_ring_learning_v1`.

## Testes executados

Godot Windows 4.7.2, build `ed1daf0bf`. Cada grupo usou um `APPDATA` temporário, e a reabertura usou o mesmo perfil sintético do teste focal. Os comandos abaixo foram executados com código de saída 0. Os [logs e a captura](../../../planning/evidence/issue-67/) registram os resultados do motor.

```powershell
& $godot --headless --path game --import
& $godot --headless --fixed-fps 60 --path game --script res://tests/ring_learning_smoke.gd
& $godot --headless --fixed-fps 60 --path game --script res://tests/ring_learning_smoke.gd -- --reopen

# Use outro APPDATA temporário para as regressões.
& $godot --headless --fixed-fps 60 --path game --script res://tests/ring_play_smoke.gd
& $godot --headless --fixed-fps 60 --path game --script res://tests/memory_learning.gd
& $godot --headless --fixed-fps 60 --path game --script res://tests/ring_smoke.gd

# Use outro APPDATA temporário para a rodada com janela e captura.
& $godot --fixed-fps 60 --disable-vsync --path game --script res://tests/ring_learning_smoke.gd -- "--capture=$capture"
```

| Verificação | Resultado observado |
|---|---|
| Conclusões reais | Deslizamento de 0,650 m. Acácia 0,500 → 0,600 por iniciativa própria. Favo 0,500 → 0,550 por solicitação. |
| Espera e teto | A segunda conclusão de Acácia durante a espera conservou 0,600. Após 30 s ativos, o clique concluído levou a 0,640. A pausa manteve o relógio ativo fixo. A fixture do teto partiu de 0,840 e atingiu 0,850 por uma conclusão real. |
| Seleção de visita | Mesmo ator, posição, curiosidade e rota na decisão de física. Com 0,500, o score 0,290 não admitiu visita. Com 0,600, o score 0,310 admitiu. Descanso e obstáculo bloquearam a visita com 0,850. |
| Eventos e retorno | Solicitação recusada, prazo esgotado, obstáculo após admissão, cliques repetidos, finalização prematura e callbacks repetidos ou atrasados foram verificados nas fixtures. O outro ator conservou seu peso. |
| Convivência e reabertura | Os dois aprenderam por iniciativa própria na cena padrão, com conclusão social. O segundo processo restaurou o snapshot V1 integral (geração 20, sequência 20 e pesos sociais 0,55/0,60), com interesses ambientais em 0,50/0,50. |
| Regressões | `ring_play_smoke`, `ring_smoke` e memória social L01–L06 passaram. |

Os coeficientes e o limiar seguem a Issue #67. A seleção usa `clamp(curiosidade - distância / (2 * SIGHT) + 0,20 * (peso - 0,50), 0, 1)` para decisões autônomas e preserva a ordenação original nas solicitações do jogador. A captura veio de uma execução automatizada com janela. O OWNER_TEST humano e o toque físico seguem pendentes.
