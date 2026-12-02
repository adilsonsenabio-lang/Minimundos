# MiniMundos — Game Design V1.0

Direção conceitual aprovada pelo proprietário. Este documento descreve objetivos de produto, não funcionalidades já implementadas. Godot 4.x e a ordem técnica First Life foram aprovadas; arquitetura detalhada e orçamentos serão validados em M0.

## Conceito
Criador de personagens + pet virtual + simulador de vida + sandbox 3D. Uma experiência acolhedora para crianças pequenas: criar uma princesa, criar seu mascote e vê-los viver, brincar e explorar juntos um MiniMundo interativo. Os personagens devem ter autonomia, e o mascote é coprotagonista, nunca mero acessório. Interface acessível sem depender de leitura; sem morte, punição por ausência ou obrigação de jogar diariamente.

## 1. Criação da princesa
Criador 3D modular com visualização giratória e zoom. Personalização de rosto, olhos, boca, sobrancelhas, pele, cabelo, penteado, cores, proporções chibi controladas, roupas, calçados, coroas, joias, laços e flores. Nome e personalidade com efeito comportamental: curiosa, aventureira, carinhosa, brincalhona, tranquila, sonhadora ou travessa. Usar peças intercambiáveis e ajustes simples, não ferramentas profissionais de modelagem.

## 2. Criação do mascote
Etapa própria, com espécies candidatas cachorro, gato, coelho, raposa, panda, hamster, tartaruga, passarinho e ovelha. Personalização de aparência, pelagem, manchas, olhos, orelhas, tamanho, acessórios e personalidade conforme espécie. Comportamentos próprios, iniciativa, brincadeiras, descobertas, cuidados e vínculo com a princesa e jogador. Quantidade de espécies inicial a definir.

## 3. Entrada no MiniMundo
Após criar ambos, entrar juntos em um mundo escolhido. Caminhada livre e exploração autônoma, com atividades que continuam durante a observação. Princesa e mascote interagem entre si e com o ambiente; o jogador pode participar sem precisar comandar tudo. Sem simular apenas animações aleatórias.

## 4. MiniLife AI (nome provisório)
IA comportamental local, sem exigir API de IA ou internet a cada decisão. Considerar necessidades, emoções, percepção do ambiente, personalidade, memória de experiências e preferências e relacionamentos. Arquitetura candidata: Utility AI para seleção de ações, Behavior Trees para execução de comportamentos complexos, pathfinding, percepção, memória e eventos sociais. Ciclo decisão -> movimento -> interação -> reação; resultados influenciam decisões futuras. Escopo e implementação incremental sujeitos a testes. Exemplo: mascote persegue borboleta, pisa na poça, princesa reage, brincam e descansam juntos.

## 5. Situações espontâneas
Eventos encadeados que decorrem de estados e oportunidades reais no mundo: descoberta de brinquedos, convites para brincar, reações a água, cuidado mútuo, descanso. Evitar loops idênticos e repetição excessiva. Cada sessão pode variar sem pressão para permanecer jogando.

## 6. Mundo interativo
Ilhas circulares tridimensionais, base fixa, centro útil amplo e objetos editáveis como plantas, flores, arbustos, árvores, cercas, pedras decorativas e poças. Montanhas, lago principal, cachoeiras e terreno estrutural não são deformáveis. Exemplos de interações: árvore (descansar, frutas, sombra), flores (plantar, regar, colher, cheirar), poças (pular, espirrar), borboletas (observar, perseguir), cogumelos (investigar), pedras (sentar, subir), troncos (equilíbrio), lago (observar peixes), fontes (brincar), escorregadores, bolas, bolhas, piquenique, casinha, ninhos. Futuras mudanças naturais: crescimento, vento, chuva, dia/noite, estações e visitantes. Presets de biomas futuros. Editor de desenvolvimento mais amplo que a interface infantil.

## 7. Relacionamentos
Vínculos entre princesa, mascote e jogador. Preferências por brinquedos, comidas, lugares e atividades podem surgir com experiências. Cuidado afetuoso, sem punição por ausência, morte ou obrigação diária.

## 8. Modos de interação
Observação autônoma; participação por toque em objetos; controle direto da princesa ou mascote; decoração por posicionamento de objetos interativos. Windows é a plataforma prioritária: validar interação com mouse e teclado; manter toque fora da fila ativa enquanto Android estiver em pausa. O modo opcional de companhia em janela compacta permanece em avaliação.

## 9. Arte e desempenho
Chibi TriPoly 3D — Stylized Low Poly. Geometria triangular real, qualidade artística e qualidade dos polígonos acima de contagem arbitrária. Sem microtriângulos artificiais; cores harmoniosas, materiais, iluminação suave, volume, expressões, silhuetas e detalhes úteis. Investir geometria onde perceptível; otimizar renderização, materiais e animações sem sacrificar beleza. Referências e modelos distintos: o projeto Princesas possui 18 moldes de referência 2D, cuja eventual utilização como referência para modelos originais 3D requer análise e autorização; não importar automaticamente, não presumir direitos comerciais. Os projetos continuam separados.

## 10. Roadmap conceitual aprovado
M0 fundação tecnológica e arquitetura; M1 criação modular princesa 3D; M2 criação modular mascote 3D; M3 entrada no mundo; M4 movimento autônomo e navegação; M5 cérebro comportamental; M6 interações ambientais; M7 emoções, memória e vínculos; M8 cuidados e brincadeiras; M9 decoração; M10 clima, estações e eventos; M11 presets temáticos; M12 progressão e coleções; M13 polimento artístico e otimização para Windows; M14 avaliação de distribuição no Windows. Android em pausa.
A enumeração acima é o mapa conceitual original, não a fila de implementação. A ordem técnica oficial aprovada está em ROADMAP.md (First Life, M0–M10). M0 está autorizada; M1 em diante não. A ordem da experiência final do jogador continua criação da princesa → criação do mascote → entrada no MiniMundo.
