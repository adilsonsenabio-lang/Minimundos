# MiniMundos — retomada em casa
Checkpoint de desenvolvimento, não versão diária nem lançamento. As cópias abaixo são independentes. Não mescle em bloco.

## Começar no notebook
1. Clone esta branch: `git clone --branch pingo/retomada-em-casa-20261214 https://github.com/adilsonsenabio-lang/Minimundos.git MiniMundos-Casa`.
2. Use Godot **4.7.2 stable**. Para o trabalho da MiniLife, abra [a candidata V1.3](../candidatas/minilife-v1.3/README.md) e siga a entrada com perfil temporário. Abra **esse** projeto Godot, não o `game/` da raiz, se quer desenvolver a V1.3.
3. Comece em modo simulado sem Ollama. Para testar o **Qwen real**, use `retomada/Abrir-V13-Qwen-Verificado.ps1 -Godot 'C:\caminho\Godot.exe'` em PowerShell 7. O script exige a mesma instalação local homologada, confere digests e porta exclusiva; recusa versões divergentes e não baixa nada. Os pesos do Qwen não estão neste repositório. Nunca copie saves reais para testar.
4. Para trabalhar em casa, crie uma branch sua a partir desta, sem sobrescrever os marcos da empresa.

## Índice
| Pasta | Conteúdo e estado |
|---|---|
| [MiniLife V1.3](../candidatas/minilife-v1.3/) | Candidata exata já arquivada no GitHub. Abriu a First Life no Windows/GTX 1650 com perfil sintético; QA de interação em partida normal ainda pendente. A decisão continua nativa. |
| [MiniLife V1.2](minilife-v1.2/game/) | Cópia isolada pré-diária, incluindo fontes de QA. Não substitui a diária #82. |
| [Integração First Life #87](first-life-integracao-87/game/) | Checkpoint do jogo de `c197e265`, separado da diária. |
| [First Life P05.3](first-life-p05.3/game/) | Checkpoint de `155a3e88`, receptividade e sinalização dos convites. |
| [First Life P1 local](first-life-p1-local/game/) | `0373054a` mais alterações locais. Preserva a cena, o percurso e as mudanças de convites que estavam sem commit. Não confundir com o P1 de 12 consultas do Qwen. |
| [Visual First Life](first-life-visual/) | Projeto editável, cinco efeitos e executor do QA visual. A versão arquivada do executor usa a pasta `game/` desta branch, não o ZIP original. O PASS anterior foi estrutural na nuvem, não benchmark da GTX 1650. |
| [APK de teste First Life](first-life-android/game/) | Fontes e preset Android debug já exportados. Godot 4.7.2, JDK 17, SDK Android/build tools. Assinatura v2/v3 verificada; sem ensaio em aparelho ou híbrida completa. |
| [Laboratório MiniLife P0](laboratorio-minilife-p0/) | Python sem dependências, dados simulados, executar `python -m unittest -v test_lab`. Não é inferência real. |
| [Notas técnicas](referencias-locais/) | Laudos selecionados e matriz de retomada, sem logs brutos/saves. |

## O que avançar primeiro
- **V1.3**: convite aceito, recusado e concluído; atividade espontânea; reflexão no diário; saída normal. O decisor nativo manda, a IA local qualifica a reflexão. Não promover sem validar.
- **Qwen3:0.6b Q4_K_M**: no PC da empresa, catálogo da cópia local confirmou `6f76d4346c34ba89df6e137fb661b4bb4daf322c1151b6ef0dfda981070a851f`, loopback e nuvem desligada. Comparar 6 cenários em duas execuções cada, contra a lógica nativa. O catálogo não equivale às 12 respostas.
- **Visual**: comparar os sete modos na mesma câmera, medir p50/p95 e verificar as duas cachoeiras, véu, pétalas, vento e luz.
- **Android**: a prévia pode ser testada com toque. Híbrida real no aparelho exige o modelo local integrado, provedor online opcional e ensaio em aparelho, sem credencial no cliente.
- **Segurança da migração**: diária #82 (`990ca4a`), Launcher #83 e saves continuam intactos. Não distribui credenciais, dados de jogador, binários de terceiros, caches ou modelos. As worktrees históricas continuam no Git; não são a base ativa do trabalho em casa.


[Inventário e critérios da varredura](VARREDURA.md).
