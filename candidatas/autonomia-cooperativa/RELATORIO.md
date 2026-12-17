# Autonomia Cooperativa · Windows x64 · 17/12/2026

## Simulação offline

Os ensaios `cooperativa` e `sugestoes` terminaram sem falhas no Godot 4.7.2. O clique no dente-de-leão soltou 12 sementes. No mesmo cenário inicial, Favo preferiu investigar de perto. Acácia respondeu assim às contribuições simuladas.

| Fontes de Acácia | Destino | Gesto | Pico de velocidade | Inclinação do olhar |
|---|---|---|---:|---:|
| Nativa | Aqui | Contemplar | 0,00 m/s | −0,13 rad |
| + Qwen | Perto | Contemplar | 0,78 m/s | −0,13 rad |
| + Groq | Aqui | Investigar | 0,00 m/s | +0,23 rad |
| + Ambos | Perto | Investigar | 1,16 m/s | +0,23 rad |
| + Ambos em ordem inversa | Perto | Investigar | 1,16 m/s | +0,23 rad |

O destino sugerido por Qwen e o gesto sugerido por Groq contribuíram no mesmo ticket. A posição de Acácia no plano X/Z passou de (−0,60, −1,55) para (0,99, −1,68) m. Cada personagem teve uma janela de até 0,65 s de simulação, encerrada antes se chegasse sua vez de decidir. A validade máxima do transporte foi de 2 s.

A escolha nativa resolveu a disputa de destino e a ausência de respostas. A fadiga vetou as sugestões e levou ao descanso. O teste também cobriu pouca curiosidade, distância, atraso, troca de ticket, contexto obsoleto, 51 respostas inválidas e 441 pares nas duas ordens. A interrupção não criou experiência. Uma observação concluída mudou a preferência seguinte, com histórico separado por personagem e limitado a quatro resultados na sessão.

## Teste real de provedores

**Pendente.** Não houve inferência real com Qwen ou Groq, chamadas pagas ou uso de chaves. Não foi confirmada uma configuração gratuita para o par. Autenticação, latência e respostas reais continuam sem validação.

## Regressão local

Zero falhas nas execuções concluídas de abertura, movimento e bola, argola, convites, Mirante, câmera, rotina autônoma e gramado com F8. Movimento usou a janela gráfica. Os demais ensaios finais usaram o modo sem janela. O teste de câmera pausou o ciclo solar com F7 para comparar a luz sob a mesma condição antes e depois do Mirante. O teste de memória verificou a independência dos históricos mesmo quando os conteúdos coincidiam.

## Limites

O teste sem janela verifica estado, física e gestos, sem comparação visual de pixels nem medição de FPS em jogo livre. Os perfis de QA ficaram isolados e fora do ZIP. Nenhum save real recebeu alterações.
