# MiniMundos I2.2 — Contrato de entrada experimental

## O que pode ser usado
A única entrada suportada para ensaios de integração da I2.2 é game/Start-I2.ps1, com dados sintéticos no Windows x64. Abrir a cena I2 diretamente no Godot (inclusive pelo editor) não substitui a pré-validação, e uma abertura direta normal é recusada. A antiga entrada sintética continua disponível para os seus próprios testes históricos, não como alternativa para I2.2.

Em um PowerShell limpo, na raiz da extração, indique o executável console confiável do Godot 4.7.2. Prepare os recursos antes da primeira sessão:

    $godot = 'C:\caminho\Godot_v4.7.2-stable_win64_console.exe'
    & .\game\Start-I2.ps1 -Godot $godot -PrepareOnly
    & .\game\Start-I2.ps1 -Godot $godot

Cada abertura cria um perfil sintético novo por padrão. Para testar restauração, escolha um ID válido de teste e passe o mesmo -ProfileId nas duas aberturas, nunca simultaneamente. Não aponte para pastas do jogo diário. O diretório de perfil não é um argumento configurável. Em um ensaio técnico, execute os testes já incluídos em game/tests/i2_windows.ps1 e game/tests/i2_gate_windows.ps1, ambos com -Godot.

## Sequência do contrato

1. O script resolve o executável informado e recusa contexto do Launcher diário e contexto de entrada conflitante. O executável confiável é uma pré-condição do ensaio; o contrato não certifica o binário da engine.
2. Verifica os caminhos do manifesto e da DLL. Compara o SHA-256 exato do manifesto e o SHA-256 da DLL I1-B selecionada **antes** de iniciar o Godot. Divergência interrompe a preparação.
3. Valida os caminhos canônicos da árvore sintética, o perfil dedicado, os componentes de diretório e os arquivos existentes. Não segue junções ou vínculos rejeitados pelo wrapper.
4. Só então o script redireciona APPDATA/LOCALAPPDATA para o perfil temporário, marca a via operacional da sessão e registra PRECHECK PASS. A cena valida o contexto/manifesto; adquire a trava exclusiva antes de habilitar os quatro gravadores. Segunda instância com o mesmo perfil retorna 3 antes de escrever. Outro perfil sintético permanece independente.
5. No fechamento normal, o jogo finaliza os gravadores e libera a trava. O script aguarda a engine, registra seu retorno, propaga recusa/falha e restaura as variáveis do processo. Encerramento brusco não garante persistência de operações ainda pendentes; o ensaio comprova reabertura do último conjunto confirmado.
6. Retorno 0: engine encerrou sem erro de script detectado; 2: recusa de admissão/preparação; 3: trava indisponível ou perfil ocupado; 4: engine retornou 0, mas a verificação do log falhou. Outros códigos da engine podem ser propagados. O marcador de operação não é um segredo, uma assinatura ou uma barreira contra processos locais maliciosos.

A conferência da cena ocorre depois que o Godot começa a inicializar; ela não substitui a verificação prévia da DLL. Não se alega equivalência com execução direta por configuração manual, nem segurança contra modificação local concorrente. Sem aumento de escopo para publicação, promoção ou produção.

## Identidades preservadas

- R3 aprovada (ZIP de referência): d2555423dc5d14d44ce70ea3661f6f37acbe28e79601801974cd3e3f2e791321.
- I2 V1 (ZIP original relido): dfe02de5e28e37ca5065c8707e43c99608d987ce5f05d4539c9be7f884827ef2.
- DLL histórica da R3 (relida): 3e67ab361f192c2bdf1eae3fe9e6c9baa64ef023b5a9f2916627b2fd94f8db17.
- DLL I1-B pinada na cópia: c0bd98eefad5b95540ec4224b6cfcb24df1abf11126aa124e4d3264de71397b8.
- Manifesto I2 preservado: 8b5dfc582bbf2fdb3eee9aaade88be9dbbdc7593353c87fbb155891d4a1c828c.

Diferenças do jogo: Start-I2.ps1 (marcação e logs após a pré-validação, restauração explícita); pilot/i2/i2.gd (exige contexto da entrada oficial); tests/i2_gate_windows.ps1 (acrescenta cobertura da recusa sem wrapper). Sem alterações no código dos gravadores, na DLL, no manifesto ou na entrada sintética anterior. Sem I3, Codex pago, GitHub, Launcher #83, #82 diária, saves reais ou migração.

## Parecer para revisão
Apto à revisão do contrato em cópia isolada. Não equivale à homologação de uma versão diária. Resultados e hashes dos logs estão em evidencias.
- **PASS:** importação e abertura da cena real em modo de teste sem interface, com pré-validação e encerramento normal.
- **PASS:** manifesto e DLL divergentes, contexto antigo e junção indevida recusados antes de executar a engine. Hardlink em manifesto de controle recusado sem criar perfil e sem alterar o SHA do arquivo de controle.
- **PASS:** segunda instância no mesmo perfil recusada; segundo perfil gravou sem alterar os quatro hashes do primeiro. Fechamento normal permitiu reabertura; recuperação após encerramento forçado preservou os quatro arquivos confirmados.
- **PASS:** abertura direta da cena I2 sem wrapper foi recusada e o perfil sintético permaneceu vazio. O piloto sintético anterior continuou funcional.
- **PASS:** após fechamento normal, as cinco variáveis do processo voltaram aos valores originais. O aviso offline do repositório de certificados do Windows não impediu os testes.

## I3: escopo do PR em rascunho

- Base empilhada no commit fixo do PR #85: 0a1297bfbd5836df647695aac04b6628efc530c0, sem editar o PR nem a sua branch.
- ZIP aprovado I2.2: bbc0d3be926d628b490e47ddb0b782bd22846a5bc1a191bbd3e2187750733433.
- Foram selecionadas apenas as diferenças reais do ZIP revisado em relação à base. Diferenças de finais de linha não foram aplicadas. O manifesto mantém os bytes fixados durante checkout com ou sem conversão CRLF, por atributo local ao seu diretório.
- Sem ativação no Launcher, exportação ou publicação de versão. O cabeçalho Godot inclui seu aviso MIT no próprio arquivo. A distribuição comercial e a revisão geral de licenças permanecem separadas.

### Validação da composição I3, Windows x64 / Godot 4.7.2

- PASS: importação, cena real headless e encerramento normal.
- PASS: validação do manifesto/DLL e portas de entrada; contexto diário, junção indevida e abertura direta sem wrapper recusados.
- PASS: exclusão mútua, escrita em segundo perfil, preservação dos hashes do primeiro, recuperação dos quatro arquivos após encerramento controlado e entrada sintética anterior.
- A base de comparação é o head do PR #85, e não o ramo diário. Não houve testes com dados reais.
