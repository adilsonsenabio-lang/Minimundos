# Persistência ambiental V1

A cena ring_persistent.tscn usa user://minilife_ring_persistent_v1. O arquivo environmental_memory.json contém apenas o envelope environmental_memory com version = 1, generation inteira de 0 a 2147483647 e ring. Este objeto contém princess e pet, cada um com weight (0,50–0,85) e wait_s (0–30 segundos ativos). Todos os números devem ser finitos. Chaves e limites são obrigatórios. A restauração antecede o primeiro tick.

Reforço elegível, pausa e saída verificam mudanças. O saldo é relativo ao relógio ativo. Após interrupção abrupta pode haver perda desde a última gravação confirmada. A trava de diretório do perfil coordena os dois arquivos. Trava residual mantém sessões posteriores em leitura. A memória social e a ambiental têm confirmações independentes.

O principal válido prevalece. Na ausência dele, a maior geração válida entre pending e bak vence, com preferência por pending no empate. Cópias corrompidas são preservadas por renomeação somente com recuperação válida. Proteção, versão desconhecida ou excesso de 64 KiB bloqueiam gravação. A promoção verifica bytes e esquema antes e depois do rename. A durabilidade física depende do sistema de arquivos.

## OWNER_TEST Windows

Use um PowerShell temporário aberto na raiz desta worktree. Defina o executável console do Godot 4.7.2 e crie um APPDATA exclusivo. Mantenha esta janela aberta entre as sessões.

```powershell
$godot = 'C:\caminho\Godot\Godot_v4.7.2-stable_win64_console.exe'
$env:APPDATA = Join-Path $env:TEMP ("minimundos-owner69-" + [guid]::NewGuid())
New-Item -ItemType Directory -ErrorAction Stop $env:APPDATA | Out-Null
& $godot --headless --path game --import
& $godot --path game res://pilot/ring/ring_persistent.tscn
```

1. Confira origem “novo” e pesos 0,50. Aguarde uma visita concluída. Anote ator, peso, espera e geração ambiental. Feche pelo X enquanto ainda houver espera.
2. Ainda no mesmo PowerShell, registre o snapshot confirmado ao fechar. O comando abaixo busca somente no APPDATA sintético recém-criado.

```powershell
Get-ChildItem -LiteralPath $env:APPDATA -Recurse -Filter environmental_memory.json | Get-Content -Raw
& $godot --path game res://pilot/ring/ring_persistent.tscn
```

3. Confira origem “principal”, pesos e geração contra o snapshot. O painel já pode mostrar alguns ticks de espera consumidos desde a abertura. Observe a retomada da contagem e os indicadores sociais separados. Feche o jogo e o PowerShell ao terminar. A fixture automática compara ambos os snapshots antes do primeiro tick.

## Verificação reproduzível

Na raiz da worktree, use `py game/tests/ring_persistent_windows.py CAMINHO_DO_GODOT_CONSOLE`. O programa cria seu próprio APPDATA temporário. O teste de concorrência mantém o primeiro processo aberto durante a tentativa de gravação pelo segundo. A simulação de interrupção reconstrói os estados de disco entre renomeações. O teste de acesso usa compartilhamento exclusivo nativo do Windows. A gravação ambiental é síncrona nos eventos e pode atrasar um tick em armazenamento lento. O teste automatizado usa Windows headless. O aceite visual cabe ao proprietário.
