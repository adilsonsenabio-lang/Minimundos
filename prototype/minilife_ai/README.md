# MiniLife AI · Jardim das descobertas

Uma princesa provisória vive em um pequeno jardim 3D. Ela procura flores, acompanha uma borboleta, joga bola e descansa à sombra. É possível observar a sessão inteira ou convidá-la para uma atividade. Este é o projeto Godot independente da Issue #7.

![Cena demonstrativa executada no Windows](tests/evidence/jardim.png)

## Abrir e experimentar

Importe o `project.godot` **desta pasta** no Godot 4.7.2 e pressione **F5**. Pela linha de comando, na raiz do repositório, execute `godot --path prototype/minilife_ai`. A cena, as malhas e os comportamentos são originais. O protótipo funciona offline.

1. Observe o destino e a caminhada da princesa. Ao chegar, ela interage com o objeto. A conclusão satisfaz uma necessidade e altera a novidade daquele lugar.
2. Clique ou toque em um objeto, ou use um botão de **Convites**. Um convite elegível interrompe a atividade anterior. Uma escolha explícita aproxima o peso da categoria de 1 e os demais pesos de 0,5.
3. Em **Diagnóstico**, acompanhe os fatores da última decisão, as necessidades atuais, os pesos e o estado do save. Alterne a personalidade ou bloqueie a rota da borboleta para observar as diferenças. **Pausar** congela a simulação. **Zerar preferências** recompõe os três pesos neutros e mantém as experiências internas.
4. Feche e abra o projeto. Os pesos e as lembranças agregadas retornam. Posição e necessidades recomeçam no jardim. O tempo fora da aplicação não entra no cálculo.

## Ciclo de decisão

| Componente | Responsabilidade |
|---|---|
| `ai/world_snapshot.gd` | Percebe alvos presentes até oito unidades e separa percepção de disponibilidade da rota. |
| `ai/action_candidate.gd` | Verifica pausa, limites do disco, alvo percebido e rota aberta. |
| `ai/utility_scorer.gd` | Pontua candidatos elegíveis. Em empates exatos, ordena os IDs e usa o gerador com semente fixa. |
| `ai/action_executor.gd` | Mantém uma ação por vez, caminha a 2,4 unidades/s e revalida o alvo até o fim da interação. |
| `ai/garden_model.gd` | Atualiza necessidades no tempo de simulação, aplica a personalidade e distingue conclusão, cancelamento e convite aceito. |
| `ai/experience_memory.gd` | Guarda por objeto quantas outras atividades terminaram desde a última experiência. Após quatro conclusões a lembrança sai da memória. |
| `ai/preference_store.gd` | Deduplica confirmações locais e atualiza exclusivamente as três categorias permitidas. |
| `ai/save_file.gd`, `ai/save_session.gd` | Validam, restauram e gravam gerações do save. Uma thread serializa as gravações enfileiradas da instância. |

A utilidade soma **40% de adequação**, **25% de novidade**, **20% de acessibilidade** e **15% de preferência**. A adequação combina a intensidade da necessidade (72%) e a afinidade da personalidade (28%). O painel expõe os quatro fatores normalizados usados na decisão. A navegação usa segmentos em um disco convexo com rotas habilitáveis. A persistência abrange o aprendizado e as experiências. Os testes podem fixar os pesos em 0,5 para comparação.

## Save local

O arquivo `user://jardim.json` fica no diretório de dados exclusivo `MiniMundos_MiniLife_Sandbox`. Para uma demonstração ao vivo, abra uma instância por perfil de save. Os testes usam arquivos sintéticos separados. O subobjeto `minilife` v1 contém apenas versão, pesos e idades de experiências por objeto. Não há histórico de cliques, relógio de ausência, identificadores pessoais ou serviços de rede.

Cada gravação valida o arquivo temporário `.pending`, conserva a geração anterior válida em `.bak` e promove o temporário. A leitura busca a primeira geração válida entre principal, pendente e backup. Um principal ilegível por versão futura ou tamanho excessivo suspende a gravação. Um principal corrompido fica preservado em `.rejected` durante a recuperação. Campos externos ao subobjeto sobrevivem ao reset e à gravação. Uma falha de escrita aparece no painel.

## Reproduzir a validação

No diretório que contém este README, use o executável padrão do Godot 4.7.2. No Windows, prefira a variante `_console.exe` para acompanhar a saída.

```sh
godot --headless --editor --import
godot --headless --quit-after 5
godot --headless --script res://tests/base_suite.gd
godot --headless --script res://tests/adaptation_suite.gd
godot --headless --script res://tests/demo_suite.gd
godot --resolution 1100x680 --max-fps 60 --disable-vsync --script res://tests/demo_suite.gd -- --benchmark
```

No PowerShell, execute `./tests/retention.ps1 -Godot 'CAMINHO_DO_GODOT_CONSOLE.exe'` para envelhecer um save sintético em 30 dias e reabri-lo em outro processo. Para guardar uma captura do teste gráfico, passe também `--capture=CAMINHO.png` depois de `--`.

Os parâmetros da fixture foram fixados no primeiro incremento. Os resultados incluem métricas e limites de interpretação. [Fixture de diversidade](tests/FIXTURE.md) · [Relatório de execução](tests/RESULTADOS.md)

### Reteste de memória

No diagnóstico, **Save aberto de** indica a origem usada ao iniciar a cena. **Última gravação** indica a situação da sessão atual. Antes de fechar, anote os três pesos de preferência e a situação da gravação. Reabra a mesma instalação e compare os pesos antes de aceitar convites. Anote se houve saída normal, retorno do segundo plano ou encerramento pelos recentes. Perfil, necessidades e contadores são estados da sessão.

Para verificar a restauração pela cena em dois processos headless, rode a partir da raiz do repositório, com um diretório descartável novo:

```sh
fixture=$(mktemp -d)
godot --headless --path prototype/minilife_ai --script res://tests/scene_restart_probe.gd -- write "$fixture/synthetic.json"
godot --headless --path prototype/minilife_ai --script res://tests/scene_restart_probe.gd -- read "$fixture/synthetic.json"
```

O primeiro processo aciona o botão de convite e fecha a cena sem esperar a conclusão da gravação. O segundo abre o mesmo arquivo sintético e mede a preferência antes de qualquer ação.

## Android privado · Issue #29

O sandbox inclui o preset **MiniLife Android privado**, arm64-v8a, ID de teste `org.minimundos.minilife.test` e versão `0.1.0-test` (código 1). O preset inicia em paisagem. O layout também reorganiza os painéis em viewport retrato, verificado de forma sintética. A orientação retrato real permanece por validar. Os convites do jardim usam apenas a trilha de mouse emulada pelo toque. O painel mantém áreas roláveis e, no Android, consulta a área segura. Ao ir para segundo plano, a cena suspende o avanço da simulação e conclui a gravação pendente. Ao retomar, mantém o estado da pausa manual. O save permanece em `user://jardim.json`, no sandbox do pacote de teste.

### Exportar no PC autorizado

Use Godot 4.7.2 estável com os templates oficiais correspondentes. Configure **Java SDK Path** e **Android SDK Path** no Godot com um JDK e Android SDK compatíveis, incluindo Platform Tools e Build Tools (`adb`, `aapt` e `apksigner`). Use uma chave local de depuração. Consulte os [requisitos oficiais](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_android.html). Em uma cópia limpa da revisão aprovada, a partir da raiz do repositório:

```sh
git rev-parse HEAD
godot --headless --path prototype/minilife_ai --editor --import
godot --headless --path prototype/minilife_ai --export-debug "MiniLife Android privado" /caminho/privado/MiniLife-Teste.apk
sha256sum /caminho/privado/MiniLife-Teste.apk
apksigner verify --verbose --print-certs /caminho/privado/MiniLife-Teste.apk
aapt dump badging /caminho/privado/MiniLife-Teste.apk
aapt dump permissions /caminho/privado/MiniLife-Teste.apk
```

No PowerShell, use `Get-FileHash -Algorithm SHA256` no lugar de `sha256sum`. Confira ID, versão, `minSdk`, ABI, certificado debug e permissões reais. O preset desativa Internet. Vincule o checksum ao SHA exato e transfira o APK apenas pelo canal privado autorizado. Se a instalação de teste já usa este pacote, mantenha a mesma assinatura e teste uma atualização pelo procedimento autorizado para preservar seus dados.

### Avaliação do proprietário

Confira autonomia, interação, aprendizagem, adaptação, personalidade, percepção, pausa, memória, reset e estabilidade. Faça um convite por toque e verifique que a mesma ação não dispara duas vezes. No diagnóstico, confira leitura, rolagem e áreas seguras. Anote os três pesos e **Última gravação**, feche por saída normal e reabra a mesma instalação. Leia os pesos e **Save aberto de** antes de novos convites. Repita com segundo plano e retorno, anotando o modo de saída. Teste também sob uso contínuo por 10 minutos. Registre FPS, tempo de quadro, temperatura ou consumo somente se medidos. Marque cada item como aprovado, falhou ou não testado. Após revisar e consentir, publique o resultado no PR #24, com marcador `[OWNER_TEST]`, alvo, versão, SHA e checksum do APK. Sem saves, logs brutos ou identificadores. A avaliação não libera marcos ou publicações.

### Contrato futuro do Launcher

Alvo `minilife`, subpasta `prototype/minilife_ai`, ref e SHA fixados na revisão, preset **MiniLife Android privado**, pré-verificação de Godot/templates/JDK/SDK e saída APK privada associada a SHA e checksum. Validação do manifesto e assinatura antes da entrega. O relatório consentido aponta ao PR #24. Uma integração executável depende de autorização separada e de APK validado.
