# MiniMundos Test Launcher para Windows

Para validar a revisão 5 (#71), siga o [OWNER_TEST sintético](OWNER_TEST_71.md). A [migração presencial futura](MIGRACAO_PRESENCIAL_71.md) exige autorização separada antes da primeira abertura real. A revisão fixa o PR #70 em `913e07f72ea1f5411089ab39a8c581ff0110d58d`; normal e companhia abrem `res://pilot/ring/ring_persistent.tscn` no mesmo perfil. O seletor também oferece a candidata #59 diretamente.

### Operação do Launcher

Abra [Abrir Launcher.cmd](Abrir%20Launcher.cmd) com dois cliques. Mantenha os arquivos deste diretório juntos. O arquivo compila e abre a interface WinForms com o .NET Framework 4.8 do Windows. O launcher requer Git no PATH e um Godot 4.x existente. O piloto foi testado com o Godot 4.7.2. A compilação é local e temporária.

1. Se o Godot estiver com um nome fora do PATH, clique em **Selecionar Godot** e escolha o executável. O caminho fica salvo neste computador.
2. Use **Jogar aprovada** para abrir a M0. Para testar o laboratório anterior, selecione **Memória da dupla (PR #59)** e clique em **Atualizar e jogar**. A interface mostra os SHAs do catálogo e o SHA em execução.
3. A primeira abertura de cada SHA baixa o projeto e prepara os recursos. As próximas sessões reutilizam a cópia e os recursos. Uma troca de executável para outra versão do Godot pode exigir nova preparação.
4. Após duas versões diferentes concluírem sessões sem erros, **Voltar à última versão** abre o SHA anterior a partir do cache, com os saves próprios daquele SHA.
5. **Abrir logs** mostra a pasta com `launcher.log`. Ela contém etapas, SHAs, códigos de saída e diagnóstico filtrado por stdout/stderr. O launcher registra a versão do motor, severidades, contagens e origens `res://` reconhecidas para evitar guardar caminhos pessoais, conteúdo dos saves ou credenciais.

## Versões e catálogo

Na revisão 2, o manifesto incluía M0 aprovada (`8c7372e948f4945fef9c3c011e421dbcd6cf9fec`) e M1 candidata (`a6743ac61a07918456faa19de7632a2da4fa97c0`). A autorização da candidata cobre teste desktop do proprietário. [Revisão do Head Coach](https://github.com/adilsonsenabio-lang/Minimundos/pull/11#issuecomment-7279531445)

**Atualizar catálogo** consulta o `manifest.json` da branch `main` deste repositório por HTTPS. Enquanto o arquivo estiver somente na branch de revisão, a consulta pode retornar indisponível e o catálogo embarcado continua em uso. Para autorizar uma nova versão, registre o SHA e a decisão no GitHub e revise a alteração do manifesto em PR com incremento de `revision`. Nesta revisão, tanto o cache quanto o catálogo remoto precisam conservar todas as versões, referências e rótulos embarcados. Trocar a candidata exige revisar o Launcher.

O launcher admite o repositório fixo de MiniMundos, `refs/heads/main` para a versão aprovada e uma referência explícita `refs/pull/N/head` para a candidata. O SHA aprovado deve estar no histórico de `main`. Na instalação da candidata, a ponta do PR precisa coincidir com o SHA autorizado. O catálogo remoto só avança a revisão após validação. Em caso de falha de rede ou divergência, as versões já instaladas continuam disponíveis pelo cache, conforme o catálogo ou o histórico de rollback.

## Onde ficam os dados

Tudo que pertence ao launcher fica em `%LOCALAPPDATA%\MiniMundos\TestLauncher`. As cópias Git ficam em `versions/<jogo>/<sha>`, os saves em `saves/<jogo>/<sha>` e os caches de processo em `cache/<jogo>/<sha>`. As variáveis de dados são configuradas apenas para os processos Godot do launcher. O rollback reabre a pasta de saves do SHA anterior. O launcher verifica alterações nos checkouts e interrompe a execução se encontrar arquivos alterados ou extras fora do cache de importação. Use o clone de desenvolvimento para editar.

O Git usa HTTPS com validação de certificados e a autenticação já configurada. O launcher mantém um bloqueio por pasta de teste e aguarda o jogo fechar antes de aceitar outra operação. O progresso indica a etapa em andamento.

## Perfis

| Jogo | Estado |
|---|---|
| MiniMundos | Habilitado com adaptador Godot e projeto em `game/` |
| meu-pequeno-pet | Aguardando validação e autorização |
| slimepet-liz | Aguardando validação e autorização |
| Princesas | Aguardando validação e autorização |
| pequenas-princesas-play | Aguardando validação e autorização |

`GameProfile` define origem, pasta e adaptador. O armazenamento e a validação de checkout são compartilhados. Um futuro adaptador HTML local pode implementar `IGameAdapter` com abertura, ciclo de sessão e isolamento adequados ao navegador. Habilitar outro jogo requer origem e catálogo revisados, confirmação da tecnologia e validação dos saves.

## Verificação em Windows

No PowerShell, dentro deste diretório:

```powershell
& '.\Testar Launcher.cmd'
& '.\Abrir Launcher.cmd' --smoke-ui
$log = Join-Path $env:TEMP ('minimundos-smoke-' + [guid]::NewGuid() + '.log')
& '.\Abrir Launcher.cmd' --smoke-window 'C:\Pasta com espaços\Godot.exe' "$log"
Get-Content -LiteralPath $log -Encoding UTF8
```

`--smoke-window` baixa os SHAs do catálogo embarcado para uma área temporária, abre cada versão por 180 quadros e verifica o rollback. Use `--smoke-godot` com os mesmos argumentos para executar por 10 quadros em modo headless. Cada teste deve terminar com código 0. Os modos de teste usam pastas com espaços e descartam seus dados temporários ao término. O log indicado no comando fica disponível para auditoria.

## Companhia no Windows

Selecione a candidata #70 ou a anterior #59 e clique em **Abrir como companhia**. O botão exige o par SHA/referência aprovado para a seleção. Abre Acácia e Favo em uma janela de 480 × 270 por cima dos outros apps, com limite de 30 FPS. Pode mover a janela pelo título e fechar com **X**. Não exige comando manual, não troca a versão do jogo normal nem registra a sessão no histórico de versões. O botão fica indisponível se o catálogo não incluir essa candidata. A abertura normal continua em **Atualizar e jogar**; Android não faz parte deste modo.

## Relatório de sessão — Launcher V2

Ao fechar o Godot depois de iniciar uma sessão pelo launcher, confira o resumo técnico e escolha **Funcionou**, **Encontrei problema** ou **Teste parcial**. A saída técnica inclui SHA, versão do Godot, duração, código de saída, diagnósticos reconhecidos do motor e uso ou renovação do cache de importação. Se a captura estiver incompleta, as contagens ficam indisponíveis. O resumo não conclui se o jogo funcionou para o proprietário.

Confira a prévia e omita informações pessoais, caminhos, dados da empresa, credenciais e logs. A observação é opcional e tem limite de 240 caracteres, com validação de formato. O launcher não inclui dados da máquina, saves ou saída bruta no relatório. A revisão de conteúdo pelo proprietário continua necessária antes de compartilhar texto livre.

- **Enviar relatório ao GitHub** pede confirmação explícita e usa a GitHub CLI já autenticada e com permissão. A rotina verifica o ID da sessão nos comentários antes de enviar e mostra a URL retornada somente após confirmação. Se houver falha, tente novamente na mesma janela para conservar o ID. A prévia fica fixa depois da confirmação, para que a tentativa use o mesmo conteúdo.
- **Copiar e abrir Issue** é a alternativa manual quando o envio por CLI está indisponível. Confirme o destino, cole o texto e publique no navegador. Confira se o ID de teste já apareceu antes de repetir. Se o navegador ou a rede estiver indisponível, recupere o texto na pasta `reports` local, acessível pela pasta superior a **Abrir logs**.
- **Salvar localmente** guarda o relatório sem fazer conexão. O catálogo de destinos desta versão permite somente o SHA M1 `a6743ac61a07918456faa19de7632a2da4fa97c0` na Issue #10 do MiniMundos, com referência ao PR #11. M0 e SHAs sem destino ficam disponíveis para gravação local, sem reabrir a Issue #1.

O marcador `[OWNER_TEST]` permite identificar a evidência no GitHub. O Head Coach consulta os relatórios no ciclo de supervisão. A avaliação não muda o estado da Issue nem autoriza merge.

**Testes:** no Windows, execute `Testar Launcher.cmd` para rodar os testes do relatório com CLI simulada e as verificações originais. No Linux com Mono 6.8 foram compilados o executável WinForms e os testes em modo C# 5. `mono Tests.exe --reports` passou as verificações de formato, dados omitidos, destino, SHA, consentimento, falhas, fallback, recibo e deduplicação. A UI em Windows, o clipboard, o navegador e o envio real via CLI não foram executados nesta rodada.

## Launcher V3 — MiniLife e catálogo público ou privado

Execute **Abrir Launcher.cmd** na pasta desta revisão. Mantenha a instalação #54 separada para continuar acessando a candidata social #50 com seu próprio perfil de dados.

O seletor continua oferecendo **MiniMundos** com M0 e a candidata e passa a oferecer **MiniLife AI** como alvo separado. O manifesto V2 fixa o PR #24, o SHA `851a71d` e a subpasta `prototype/minilife_ai`. Se a ponta mudar, a instalação de uma nova cópia é recusada até atualização revisada do catálogo. O save usa `saves\minilife\<SHA>\MiniMundos_MiniLife_Sandbox` sob a pasta do launcher. Cache, checkout e histórico também ficam separados por alvo. Saves existentes permanecem onde estão. O teste humano da memória ainda está pendente.

O relatório do SHA MiniLife listado permite postagem consentida no PR #24. M1 mantém a Issue #10 como destino e M0 permite gravação local. Se um alvo trocar de SHA, o destino de relatório correspondente também requer atualização revisada do launcher. Nenhum outro protótipo é habilitado por esta versão.

**Atualizar catálogo** consulta primeiro a URL pública fixa. Se a rede ou visibilidade impedir a leitura, tenta o endpoint fixo do GitHub CLI, com a sessão já configurada para `github.com`. Se precisar autorizar acesso, use `gh auth status` e o fluxo oficial do GitHub CLI fora do launcher. O Git continua usando a configuração de credenciais local para o fetch sem prompts. Falhas 401, 403 ou 404 são informadas sem detalhes de credenciais. O catálogo embutido de revisão 4 prevalece sobre o cache de revisão 3. A atualização só grava uma revisão válida e não degrada para uma revisão mais antiga.

No Windows autorizado, execute **Testar Launcher.cmd**, abra a interface e confira M0, M1 e MiniLife. No MiniLife, altere uma preferência, feche e reabra o mesmo SHA, confira o diretório de dados isolado e revise a prévia [OWNER_TEST]. A validação autenticada com um repositório privado real ainda depende de autorização e ambiente próprios.

## Histórico da revisão 4 — OWNER_TEST da candidata #59 no Launcher #60

1. Antes do primeiro jogo, decida se quer começar com a memória direta de #55. Abrir a candidata pode criar um save no destino e impedir a importação inicial. A origem habitual é %APPDATA%\Godot\app_userdata\MiniMundos\minilife_duo_v1. O destino é %LOCALAPPDATA%\MiniMundos\TestLauncher\saves\minimundos\64882b5e2a03587081c7a8dabd6dd0518912b2f2\Godot\app_userdata\MiniMundos\minilife_duo_v1. Confira essas pastas localmente. O save V1 não contém SHA. Confirme que a última sessão que escreveu na origem veio desse commit com git rev-parse HEAD no checkout direto e com seu registro de teste. Em caso de dúvida, pare.
2. Para importar com o proprietário presente, feche normalmente ambos os laboratórios, inclusive instâncias iniciadas pelo editor, e mantenha-os fechados durante a cópia. No PowerShell aberto nesta pasta, execute `.\Importar-MemoriaV1.ps1 -ConfirmarOrigem59ELaboratoriosFechados`. O script reserva ambas as pastas usando a trava do jogo, verifica os campos V1 e aceita backup válido de geração anterior com sequência compatível. Exige destino vazio, copia o principal por arquivo temporário e promoção sem sobrescrita e confere os bytes. Em caso de recusa ou interrupção, preserve todas as cópias e consulte o roteiro de recuperação #55. O original continua disponível para uso no Godot direto. Para reverter uma importação, feche os dois laboratórios e arquive a pasta de destino inteira em uma nova pasta local, preservando a cópia.
3. Abra **Abrir Launcher.cmd → MiniMundos → Candidata**. Confira PR #59, SHA acima, projeto `game`. **Atualizar e jogar** deve abrir `res://pilot/memory/memory.tscn`. No painel de Acácia e Favo observe **principal** após importação, os pesos individuais, sequência e geração. Aguarde **salvo**, anote os valores e feche pelo **X**.
4. Com a mesma seleção, clique em **Abrir como companhia**. Confira a janela 480 × 270 sempre no topo e os dados retomados no mesmo perfil. A dupla pode gerar eventos logo após a carga. Feche, reabra normalmente e confira **principal**. Verifique que **Aprovada** e o sandbox #24 deixam companhia indisponível. Registre [OWNER_TEST] com modo, SHA, resultado e pendências. Mantenha saves, caminhos e logs privados no PC.
5. A regressão do Launcher usa **Testar Launcher.cmd**. Para exercitar apenas a importação com fixtures descartáveis, execute `.\Testar-MemoriaV1.ps1`. O script de testes usa perfis temporários exclusivos.
