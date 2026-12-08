# OWNER_TEST da candidata experimental R3 (Windows x64)
Não abra a versão diária para este teste. Extraia o ZIP em uma pasta separada. Na raiz da pasta extraída:
```powershell
& ./game/tests/episodic_windows.ps1 -Godot "$HOME\Desktop\GAMES\Godot_v4.7.2-stable_win64_console.exe" -Mode OwnerTest
```
Ajuste somente o caminho do Godot Console para o Godot 4.7.2, se necessário. As duas aberturas usam um único perfil novo, sintético e separado da R2. Nenhum save real é lido.

1. Na primeira abertura, deixe Acácia e Favo completar uma visita e outras atividades. Anote contadores, último episódio e contexto de cada um depois que o painel indicar “salvo”. “Pendente” significa que as alterações em RAM ainda não foram confirmadas no disco. Não encerre à força num teste humano.
2. Feche normalmente. O roteiro abre a segunda sessão no mesmo perfil. A origem deve ser “principal”. Compare os contadores, últimos episódios, contexto e pesos de Companhia, Argola e Flores antes de solicitar novas atividades. “Sem alterações” é normal até a primeira gravação da segunda sessão.
3. Observe se há travadas enquanto os personagens concluem atividades. Relate o que viu como PASS/FAIL, separado das evidências automatizadas.

QA automatizada reproduzível na raiz:
```powershell
& ./r3-qa.ps1 -Mode Integrity
& ./r3-qa.ps1 -Mode Visual
& ./r3-qa.ps1 -Mode Benchmark -R2Zip "C:\caminho\MiniMundos_Persistencia_Episodica_R2.zip"
```
O benchmark verifica o SHA da R2 antes de usá-la. Fechamento forçado, contenção e atraso simulado são exercitados apenas pelo roteiro automático em perfis e cópias descartáveis. Não execute a R3 como atualização, migração ou substituição do Launcher.
