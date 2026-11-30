# Execução da Issue #7 · 30/11/2026

Godot `4.7.2.stable.official.ed1daf0bf`, Windows, GDScript, projeto isolado. A auditoria de referência foi aceita no SHA `3fc64e167b2db7998998aa6e7558cfda1947020f`. A base passou antes do início da aprendizagem, no incremento registrado em `2512b782e2d51b5819b8773835e6612b3884606e`. Os comandos reproduzíveis estão no [README](../README.md).

## Seleção, segurança e autonomia

A fixture simétrica usa 100 decisões por semente. A meta prévia era observar as três categorias, limitar a maior sequência a três e reproduzir exatamente o trace por semente. A tabela usa a ordem **brincar / explorar / descansar**.

| Semente | Com memória | Entropia normalizada | Maior sequência | Controle sem memória | Entropia do controle | Maior sequência do controle |
|---|---|---:|---:|---|---:|---:|
| 7 | 33 / 34 / 33 | 0,99991 | 1 | 33 / 37 / 30 | 0,99664 | 3 |
| 41 | 33 / 33 / 34 | 0,99991 | 1 | 40 / 25 / 35 | 0,98354 | 4 |
| 2026 | 34 / 33 / 33 | 0,99991 | 1 | 28 / 45 / 27 | 0,97330 | 5 |

Traces idênticos no replay, inclusive com ordem de candidatos invertida. Com uma única opção, a sequência chegou às 100 escolhas esperadas. No jardim livre, 18.000 passos de 1/60 s por perfil produziram 67 conclusões para Curiosa, 65 para Brincalhona e 66 para Tranquila. Cada perfil visitou os quatro objetos. As invariantes verificadas em todos os passos detectaram zero ações inelegíveis e zero saídas do disco.

A suíte também exercitou percepção fora do alcance, alvo removido durante a caminhada, rota bloqueada durante a interação, pausa, alvo e ator fora da ilha, convite interruptivo, ausência de opções e rejeição de uma segunda ação simultânea.

## Preferências, experiências e save

| Ensaio sintético | Resultado observado |
|---|---|
| Quatro escolhas explícitas de brincar desde 0,5 | Brincar chegou a 0,841796875. A repetição do ID e uma categoria desconhecida mantiveram o estado. |
| Oito escolhas posteriores de explorar | O cruzamento ocorreu na terceira. Ao fim, brincar = 0,6471323472, explorar = 0,9499435425. No mesmo contexto simétrico, a seleção passou de bola para flores. Descansar continuou elegível. |
| Trinta escolhas alternativas após as quatro iniciais | Brincar = 0,5144891654, a 0,0144891654 da neutralidade. Reset explícito devolveu 0,5 aos três pesos. |
| Simulação sem convites | Dois minutos de decisões autônomas preservaram os pesos neutros e geraram experiências internas. |
| Fechamento e retorno | Escrita e leitura em processos Godot distintos preservaram pesos e memória. Outro ensaio retrocedeu a data de modificação do arquivo em 30 dias. O SHA-256 ficou idêntico após a leitura. |
| Schema e recuperação | 16 entradas inválidas rejeitadas, incluindo NaN, infinito, versão, campos, idade e tipos inválidos. Campos ausentes ganharam valores neutros. Um backup válido e uma promoção interrompida foram recuperados. O principal corrompido ficou preservado e uma versão futura ficou intacta. |
| Escrita em thread e reset | Duas atualizações seguidas chegaram ao disco, a última experiência sobreviveu ao encerramento e o campo sintético externo foi preservado. |

A primeira execução adaptativa revelou que o JSON do Godot devolvia como decimais as idades inteiras das experiências. A restauração agora normaliza os valores validados. A suíte e o ensaio de reinício passaram após a correção.

## Cena e custo no desktop

Importação pelo editor e inicialização da cena principal por cinco frames em headless retornaram código 0. A suíte da cena injetou um clique na posição projetada da bola e exercitou convites, pausa, bloqueio de rota, reset, personalidade e diagnóstico. A execução gráfica também verificou o layout em 560 × 720 e voltou para 1100 × 680. A [captura da execução](evidence/jardim.png) mostra o jardim e os controles.

O ajuste para janelas estreitas revelou que o servidor headless precisava de uma dimensão lógica explícita para o teste de clique. A fixture headless passou a usar 1100 × 680. A execução gráfica usa as dimensões reais da janela.

Intel Core i5-3330, GeForce GTX 1650, OpenGL 3.3 Compatibility, um ator, janela de 1100 × 680, VSync desligado e limitador de 60 FPS. Ambos os modos começaram com a semente 41 e receberam os mesmos convites sintéticos. Medição de quadro entre notificações de pós-renderização, com 60 quadros de aquecimento e 300 amostras por modo. O ensaio de CPU mediu 10.000 seleções individuais por modo, incluindo a criação do snapshot. A memória representa alocações estáticas informadas pelo Godot, em MiB.

| Medição | Básico p50 / p95 / p99 | Adaptativo p50 / p95 / p99 |
|---|---|---|
| Seleção (µs) | 50 / 60 / 77 | 50 / 59 / 72 |
| Intervalo de quadro (ms) | 16,662 / 17,053 / 17,227 | 16,661 / 17,037 / 17,175 |
| Memória estática (MiB) | 38,477 / 38,483 / 38,483 | 38,771 / 38,777 / 38,777 |

### Extrato dos logs

```text
BASE verificações=27 falhas=0
ADAPTAÇÃO cruzamento=3 após oito={ "brincar": 0.64713234716797, "explorar": 0.94994354248047, "descansar": 0.5 } decisões=bola -> flores
ESQUECIMENTO brincar=0.5144891654261
SAVE entradas inválidas rejeitadas=16 backup, pendente, reset e versão futura verificados
ADAPTAÇÃO verificações=42 falhas=0
RESTART_OK write
RESTART_OK read
DEMO verificações=8 falhas=0
DEMO verificações=12 falhas=0
```

## Limites

A simulação cobre quatro objetos, três personalidades e trajetos diretos em terreno convexo. O teste de corrupção reproduz estados de arquivo intermediários. Queda real de energia, sessões gravando simultaneamente no mesmo save, Android, iPad, toque físico, exportações e aquecimento prolongado permanecem sem validação. As medidas são de uma execução local curta por modo, com quadros limitados a 60 FPS. Os coeficientes de utilidade e aprendizado são parâmetros do protótipo. Integração ao jogo principal, arte definitiva e aceite de marco dependem de decisões próprias.
