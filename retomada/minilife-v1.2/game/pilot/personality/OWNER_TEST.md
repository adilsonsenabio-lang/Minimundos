# Personalidade Individual V1

Cena piloto `res://pilot/personality/personality.tscn`, derivada do PR #70. Acácia (`princess`) recebe +0,03 para companhia e Favo (`pet`) recebe +0,03 para argola. Os demais termos de personalidade valem zero. A seleção autônoma usa a soma limitada a 0–1. A companhia usa o desejo atual como base e reúne peso de companhia e novidade no termo de memória. A argola usa curiosidade e distância como base e o peso ambiental como memória. O painel mostra os valores atuais arredondados a três casas, inclusive quando algum filtro impede a ação.

A personalidade atua apenas na seleção autônoma e mantém os limiares de 0,72 e 0,30. Os controladores existentes continuam decidindo elegibilidade, resposta a convites, rotas, intervalos, interrupções e retorno à rotina. Solicitações do jogador usam a lógica e a ordenação anteriores. As duas memórias continuam no esquema V1 e são restauradas antes do primeiro tick em `user://minilife_personality_v1`. As tendências vêm da cena e ficam fora dos arquivos de memória.

## Windows com Godot Console 4.7.2

Execute a partir da raiz desta worktree e informe o executável local. Cada chamada cria valores temporários exclusivos para `APPDATA` e `LOCALAPPDATA`. As duas sessões de cada chamada compartilham o perfil criado pelo roteiro.

```powershell
$godot = 'C:\caminho\Godot_v4.7.2-stable_win64_console.exe'
powershell -NoProfile -ExecutionPolicy Bypass -File game/tests/personality_windows.ps1 $godot
powershell -NoProfile -ExecutionPolicy Bypass -File game/tests/personality_windows.ps1 $godot -OwnerTest
```

### OWNER_TEST visual

1. Na primeira janela, leia as linhas de Acácia e Favo. Na companhia de Acácia e na argola de Favo, a terceira parcela deve ser +0,030. As duas memórias devem indicar **novo**. Confira os pesos iniciais de 0,500 e observe quando a elegibilidade muda com a distância, o descanso ou uma interação em curso.
2. Observe por cerca de 90 segundos. Registre quem explora, descansa, convida ou visita a argola. Os tempos e as quantidades variam com o estado da dupla. Clique em um personagem e na borda da argola em momentos em que estejam disponíveis. Observe a origem solicitada, a reação e o retorno à rotina. Tente novamente durante uma interação ou descanso e confira o resultado no painel.
3. Após conclusões social e ambiental, confira **salvo**, anote os pesos e feche a primeira janela pelo X. Na segunda, procure **principal** em ambas as memórias e compare os pesos na abertura. A espera no painel já pode ter consumido alguns ticks. Feche pelo X e registre os passos observados e os que ficarem pendentes.
4. Use a saída do teste automatizado para comparar decisões nos limiares e a restauração anterior ao primeiro tick. O teste visual valida legibilidade, comportamento percebido e interação com a janela do Windows.

Os logs ficam no diretório temporário exibido pelo roteiro. A rodada automatizada é headless e usa tempo simulado fixo. O aceite visual cabe ao proprietário.


## Evidência automatizada

A importação e os quatro modos do roteiro passaram no Windows com Godot 4.7.2 (`ed1daf0bf`). [Log da execução](../../../planning/evidence/issue-73/windows.log).

| Modo | Resultado |
|---|---|
| `decisions` | Com o mesmo contexto e pesos neutros, a personalidade mudou companhia de 0,700 para 0,730 e argola de 0,290 para 0,320. Um peso aprendido de 0,750 acrescentou 0,050 e inverteu cada escolha. A fixture também verificou recusa, cancelamento, descanso, rota, distância, exclusão entre as atividades e solicitação do jogador. |
| `observe` | Em 90 segundos simulados os dois iniciaram companhia, visitaram a argola, exploraram e descansaram. Houve conclusão de companhia. A amostra descreve esta execução. |
| `writer` e `reader` | A segunda sessão restaurou o snapshot social integral e os pesos ambientais exatos, antes do primeiro tick. O saldo ambiental coincidiu dentro de 10⁻¹² s, tolerância para arredondamento decimal do JSON. Novas conclusões durante as esperas restauradas conservaram os pesos. |

O ambiente headless registrou uma falha de leitura do repositório de certificados raiz do Windows. A importação e os testes de simulação local saíram com código 0.
