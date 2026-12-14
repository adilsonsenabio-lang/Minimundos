# MiniLife V1.3 — validação integrada | Ninhobit Studio
- Windows ANDRADE, Godot 4.7.2, NVIDIA GTX 1650. Cópia QA separada da jogável. Modelo isolado Qwen3 0.6B em loopback e sem nuvem.
- Bola concluída por contato pelos dois via convite. Ollama respondeu em 4.915 ms (Favo) e 2.574 ms (Acácia), com dois sinais separados de +0,025. 297 e 156 quadros desenhados durante as respostas; maiores intervalos 28,105 ms e 26,324 ms.
- Comparação controlada com mesma posição, estado e semente: Favo escolheria descanso (0,53174) sobre a bola (0,52882). Com sinal real +0,025, bola 0,55382, escolhida e sinal consumido. Em ramo separado com cansaço 0,99 e o mesmo sinal, o repouso obrigatório venceu e o sinal não foi gasto. Este não é um teste estatístico de frequência durante jogo livre.
- Offline: duas reflexões simuladas, nenhum novo sinal, saída 0. Parser rejeitou exemplos inválidos. Ensaio gráfico controlado encerrou com código 0; não resolve retroativamente V1.2, não homologa estabilidade geral nem mede apresentação no monitor. Aviso do repositório de certificados do Windows apareceu, mas não bloqueou esta rodada.
- A cópia jogável usa Jogar-V13.cmd. Ainda falta avaliação livre do criador. Sem mudanças na diária, Launcher, GitHub, Ollama original e saves reais.
- SHA-256 gráfico: B04041A766C6F1F50046EE7D0AF9794794F2BAD0334E6104AA7CFBA1F7602F2E
- SHA-256 offline: 561DFDACD94C129C8D4149F77B79AA21308B65A014DB1A376145DBCB05AB339C
- SHA-256 atalho #82: 577AD2D42EF4E784FC1ECC85775ECDADE28B5566D751042A49C7C2704D5E0EB7
