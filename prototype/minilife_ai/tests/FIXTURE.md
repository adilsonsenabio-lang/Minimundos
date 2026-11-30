# Fixture simétrica de diversidade

Parâmetros fixados antes da primeira execução, a partir do contrato aceito do PR #18. Um ator na origem de um disco de raio 6. Três alvos distintos no mesmo ponto (1, 0), habilitados e acessíveis. Esta sobreposição só existe no teste do seletor. Uma ação por categoria, adequação neutra (necessidades e afinidades 0,5), preferência 0,5, memória inicial vazia. Percepção até 8 unidades. A posição, o contexto e os pesos são repostos a cada decisão. Somente a memória de conclusões e o gerador avançam.

Executar 100 decisões para cada semente 7, 41 e 2026. Empates exatos usam um gerador inicializado uma vez por trace e candidatos em ordem de ID. Após cada decisão, registrar uma conclusão sintética. Medir histograma, entropia normalizada por log(3) e maior sequência de uma categoria. Metas da auditoria: três categorias, maior sequência até três, zero seleções inválidas e reprodução integral com a mesma semente. Controle sem memória usa as mesmas sementes e contexto. Com uma única opção, a sequência de 100 é legítima.

O cenário de simulação livre usa posições, durações, perfis e necessidades variáveis. Seus histogramas são observações separadas da meta da fixture.
