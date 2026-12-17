# MiniMundos · First Life · Autonomia Cooperativa

## Jogar no Windows x64

Extraia a pasta inteira em um caminho curto e gravável, como `C:\Jogos`. Abra **JOGAR-Ilha-Viva.cmd**. O pacote inclui o Godot 4.7.2 e suas licenças. Na primeira abertura, aguarde a importação local da arte. O modo padrão funciona offline.

Clique na cabeça branca de um dente-de-leão. Acácia e Favo também espalham sementes ao passar. Experimente durante uma pausa perto dos dois, com a câmera inicial. Espere a flor rebrotar ou escolha outra. A dispersão depende da flor estar cheia, visível e do limite de sementes em voo.

Cada personagem precisa ter visão da dispersão e estar livre. Observe se fica onde está, se acompanha as sementes ou se segue a própria rotina. A direção do vento, os obstáculos, a distância, as necessidades e as experiências recentes podem mudar a reação. Acácia começa cansada. Favo se expressa por movimento. O Caderno é opcional.

**F3** mostra a decisão e a origem da sugestão. **F8** alterna o contador de FPS. Gire com o botão direito, use a roda para ajustar a distância e **R** para recentrar. **Esc** cancela ou recusa. **C** aproxima a margem. **F6** muda o horário e **F7** pausa o ciclo.

## Comparar sem serviços externos

No PowerShell da pasta extraída, execute uma opção por vez. Cada linha abre um perfil novo.

```powershell
.\JOGAR-Ilha-Viva.cmd -Limpo
.\JOGAR-Ilha-Viva.cmd -Limpo -Simular Qwen
.\JOGAR-Ilha-Viva.cmd -Limpo -Simular Groq
.\JOGAR-Ilha-Viva.cmd -Limpo -Simular Ambos
```

Em `-Simular`, as fontes de demonstração propõem outro destino ou outro gesto quando há alternativa elegível. Respondem em tempos diferentes e aparecem como Qwen_sim e Groq_sim. A decisão continua individual. Nenhum desses comandos precisa de chave, internet ou modelo instalado. Para comparar exatamente o mesmo estado, veja o ensaio `cooperativa` em **VALIDACAO.md**.

Os perfis ficam em `perfis-p51\jogo` nesta extração. Os ensaios criam perfis isolados em `perfis-p51\teste`. As quatro experiências mais recentes com sementes de cada personagem só duram até fechar o jogo.

## Integrações opcionais

`-Qwen` habilita o Ollama local em 127.0.0.1 na porta 11434 com qwen2.5:3b já instalado. `-Groq` exige um gateway local preexistente na porta 11435, compatível com /openai/v1/chat/completions, e a confirmação externa ILHA_GROQ_FREE_GATEWAY=1. O jogo não configura o gateway nem verifica a franquia do provedor. Só habilite integrações com uso gratuito confirmado. A autenticação fica fora do jogo. Não informe chaves ao launcher. As opções de rede são incompatíveis com QA e simulação.

## Verificar e reconstruir

Confira o SHA-256 do ZIP pelo arquivo .sha256 ao lado dele. O manifesto interno **SHA256SUMS.txt** cobre os arquivos distribuídos. Para recriar o ZIP, use o Windows PowerShell 5.1 em uma extração limpa, com a mesma versão do .NET Framework. Execute antes de jogar, pois a importação pode atualizar metadados. Escolha uma pasta existente sem ZIP de mesmo nome.

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Empacotar.ps1 -Destino .
```

O script valida os arquivos, mantém a ordem e a data das entradas e exclui perfis, cache e logs. Consulte **RELATORIO.md** para resultados e limites dos testes.
