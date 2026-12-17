# Como repetir os ensaios

Extraia o ZIP em uma pasta gravável. No PowerShell dessa pasta, rode os dois testes direcionados. Ambos usam o jogo e a física do Godot, com respostas simuladas e sem consultas de rede.

```powershell
.\JOGAR-Ilha-Viva.cmd -QA sugestoes -Headless
.\JOGAR-Ilha-Viva.cmd -QA cooperativa -Headless
```

- **sugestoes** verifica o contrato de dados, a ordem de chegada, callbacks assíncronos, falta de resposta, duplicação, ticket trocado, expiração antes e depois da recepção, contexto, ocupação, descanso e isolamento entre personagens.
- **cooperativa** injeta um clique na flor real na mesma cena preparada a cada execução. Compara a decisão nativa e três configurações simuladas. Mede a posição de chegada, o pico da velocidade e a inclinação do olhar. Também testa conflito, veto, visão, interrupção e influência da memória. As linhas COOP identificam cada cenário.

O launcher cria um perfil vazio por execução, mostra a pasta com jogo.log e retorna 0 após validar o marcador final de sucesso. A saída esperada termina em `fim falhas=0` nos dois modos. O modo QA recusa as opções de integração externa.

## Regressão Windows

```powershell
.\JOGAR-Ilha-Viva.cmd -QA smoke -Headless
.\JOGAR-Ilha-Viva.cmd -QA movimento
.\JOGAR-Ilha-Viva.cmd -QA argola -Headless
.\JOGAR-Ilha-Viva.cmd -QA convites -Headless
.\JOGAR-Ilha-Viva.cmd -QA mirante -Headless
.\JOGAR-Ilha-Viva.cmd -QA companhia -Headless
.\JOGAR-Ilha-Viva.cmd -QA autonomia -Headless
.\JOGAR-Ilha-Viva.cmd -QA gramado -Headless
```

Os ensaios gráficos usam uma janela oculta. O passo fixo de simulação não mede o FPS em jogo livre. O modo companhia verifica a transição para a câmera manual e o retorno ao enquadramento anterior.
