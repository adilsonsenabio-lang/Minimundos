# Varredura de continuidade — 14/12/2026

## O que foi comparado
- Cópia principal, 11 outros checkouts Windows do MiniMundos, 18 worktrees de issues e os checkouts First Life #87, P05.3 e P1. Também foram verificados os diretórios MiniMundos em GAMES e os candidatos temporários V1.2/V1.3.
- Marcos locais: main `c1ae505`, diária #82 `990ca4a`, Launcher #83 `1289d6c`, memória episódica #85 `0a1297b`, V1.3 `51ca33c`. A fundação #82 faz parte do histórico desta branch; os checkouts antigos não são novas diárias.
- Alterações antigas encontradas: importações regeneradas (GLB/texturas), UIDs de teste, reserialização do editor (inclusive valores de dispositivo local) e preset Android antigo. Não carregue esses deltas para a candidata atual.
- Alteração de desenvolvimento a resgatar: P1 da First Life estava em `0373054a` com sete arquivos modificados, incluindo cena, runtime, ator, teste e roteiro. A pasta `first-life-p1-local/game` inclui as sete versões locais.
- Os nove pacotes I2/I4/I5/I6 encontrados na pasta do estúdio são marcos de testes antigos, não a linha ativa. Não migramos logs ou a conta do Codex. O histórico e os checkpoints jogáveis não precisam dessas sessões para compilar.

## Ferramentas e limites
- A branch inclui fontes, cenas, assets e testes no recorte; não inclui cache do editor, capturas brutas, credenciais, pacotes do SDK, Ollama, pesos, executáveis, chaves de assinatura ou saves.
- Para V1.3: `verify_v13.gd` e o diretório `tests/` estão presentes nesta branch de retomada. Este material é de QA, não muda a entrada lúdica nem a branch original V1.3. Não reinicie a instrumentação ETW só porque os testes estão guardados.
- A configuração Android do projeto de teste está no repositório; gere outra assinatura de depuração se necessário, nunca use a chave de produção. O APK de teste é uma entrega privada separada.
- Para migrar o Qwen, veja a identidade esperada no README. Se a versão instalada no notebook não bater, use reflexão simulada enquanto provisiona uma cópia equivalente. Não copie a pasta inteira de dados do Windows da empresa.

