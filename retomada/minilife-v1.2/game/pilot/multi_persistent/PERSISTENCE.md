# Memória floral V1

A cena `res://pilot/multi_persistent/multi_persistent.tscn` usa exclusivamente o perfil sintético `user://minilife_multi_persistent_v1`. No primeiro uso, cada personagem começa com peso 0,50 e espera zero. O perfil tem três arquivos independentes. Companhia usa o contrato social V1 e a argola usa o contrato ambiental da #69.

```json
{"flower_memory":{"version":1,"generation":1,"flowers":{"princess":{"weight":0.6,"wait_s":30},"pet":{"weight":0.5,"wait_s":0}}}}
```

O exemplo mostra o primeiro reforço autônomo de Acácia. As chaves são exatas. A geração é inteira de 0 a 2147483647. Peso e espera são números finitos nos intervalos fechados 0,50–0,85 e 0–30 segundos. O limite por cópia é 65536 bytes. Apenas o tempo ativo consome a espera. A leitura ocorre antes do primeiro tick e descarta estado transitório de visitas. A serialização decimal pode arredondar a última casa da espera. O teste admite erro inferior a 1e-12 segundo.

O reforço válido, a pausa e a saída verificam o snapshot. Uma mudança gera uma gravação síncrona, que pode atrasar um tick em disco lento. O painel mostra os pesos e saldos em RAM, a origem lida ao abrir e a última geração confirmada. Em perfil novo ou protegido sem cópia válida, zero indica ausência de geração carregada. Uma falha conserva a última confirmação e permite aprendizagem temporária.

O escritor adquire as travas de diretório social, ambiental e floral nessa ordem. A cena libera as suas travas na ordem inversa. Uma trava residual mantém a proteção em aberturas posteriores. Uma cópia protegida por versão, acesso, redirecionamento ou tamanho impede a escrita correspondente. O escritor floral também exige predecessores graváveis. O principal válido tem prioridade. Na falta dele, vence a maior geração válida entre pending e bak, com preferência por pending no empate. Cópias inválidas sem recuperação válida permanecem protegidas. Com uma cópia válida, a próxima escrita preserva bytes inválidos em arquivos .rejected antes de recuperar e promover a nova geração. A promoção verifica conteúdo e esquema.

Cada arquivo confirma sua própria geração. Uma interrupção pode deixar gerações de momentos diferentes e perder alterações desde a última confirmação. A durabilidade física depende do filesystem e do dispositivo. Os ensaios cobrem falhas de acesso e estados intermediários construídos em disco sintético. Queda física de energia está fora da cobertura.

## OWNER_TEST Windows em duas sessões

Na raiz da worktree, abra PowerShell e substitua o caminho do Godot. O runner cria diretórios temporários novos para APPDATA e LOCALAPPDATA e reutiliza o mesmo perfil nas duas janelas.

```powershell
$godot = 'C:\caminho\Godot_v4.7.2-stable_win64_console.exe'
powershell -NoProfile -ExecutionPolicy Bypass -File game/tests/flowers_windows.ps1 $godot -MultiPersistent -OwnerTest
```

1. Na primeira janela, confira origem nova, pesos florais 0,50 e espera zero. Observe uma visita completa e acompanhe o peso do visitante e a geração confirmada. Um primeiro reforço autônomo leva a 0,60 e um primeiro reforço solicitado leva a 0,55.
2. Anote ator, peso, geração e saldo de espera. Feche pelo X com espera positiva. O encerramento pode confirmar uma nova geração com o saldo atualizado.
3. Na segunda janela, confira origem principal e o mesmo peso. A espera retoma do saldo salvo e já pode ter consumido alguns ticks até a leitura do painel. Confira os indicadores independentes de companhia e argola e a legibilidade dos dados dos dois personagens. Registre resultados e feche pelo X.

## Reprodução automatizada

```powershell
py game/tests/ring_persistent_windows.py $godot --flowers
```

A suíte usa as visitas, a escolha contextual e os snapshots das fixtures #69 e #77. O log Windows está em `planning/evidence/issue-79/windows.log`. A inspeção visual cabe ao proprietário.
