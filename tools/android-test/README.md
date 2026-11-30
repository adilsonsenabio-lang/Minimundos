# Teste privado da M1 no Android

Este projeto de avaliação usa a cena da M1 do PR #11 (`a6743ac61a07918456faa19de7632a2da4fa97c0`) e um painel separado para o proprietário. A revisão exibida identifica o commit da ferramenta que preparou a build. A preparação extrai arquivos registrados no Git para uma pasta nova, sem importar arquivos locais nem modificar `game/`. O projeto normal não carrega o painel.

## Gerar no PC autorizado

1. Use Godot 4.7.2 estável, Git e Python 3.9 ou superior. Instale os **Export Templates** da mesma versão pelo gerenciador do Godot, o JDK e o Android SDK segundo a documentação oficial da engine. O SDK deve incluir Platform Tools e Build Tools com `adb`, `apksigner` e `aapt`. Confirme no editor os caminhos **Java SDK Path** e **Android SDK Path** e a configuração da chave de depuração. Use a chave local de teste.
2. Faça checkout do commit revisado da branch deste PR. Na raiz do repositório, rode os comandos abaixo no PowerShell. Escolha outra pasta temporária se ela já existir. Substitua `godot` pelo caminho para o executável de console da mesma versão quando ele não estiver no PATH.

```powershell
$projeto = Join-Path $env:TEMP "MiniMundos-M1-teste"
$apk = Join-Path $env:TEMP "MiniMundos-M1-teste.apk"
python tools/android-test/prepare.py $projeto
godot --headless --path $projeto --editor --import
godot --headless --path $projeto --export-debug "Android teste privado" $apk
if ($LASTEXITCODE -ne 0) { throw "Exportação falhou" }
Get-FileHash -Algorithm SHA256 $apk
apksigner verify --verbose --print-certs $apk
aapt dump badging $apk
aapt dump permissions $apk
```

Confira identificador `org.minimundos.ownertest`, ABI `arm64-v8a`, versão `0.1.0-test`/código 1, status de depuração e certificado de teste esperado. Confira as permissões reais do APK antes de transferir. O preset não ativa a permissão de Internet. Compare o SHA-256 após a transferência privada. Se o aparelho autorizado já estiver configurado para ADB, instale com `adb install "$apk"`. Caso contrário, use o procedimento de instalação já autorizado para o aparelho. Não compartilhe o APK em canais públicos.

## Testar e relatar

Abra **MiniMundos Teste Android**. Arraste com um dedo para orbitar, abra e feche a pinça para zoom, mova dois dedos juntos para pan e use **Recentralizar**. Alterne entre um e dois dedos para procurar saltos. Confira retrato e paisagem quando disponíveis e observe a estabilidade durante o uso. O painel **Teste do proprietário** exibe base, revisão e versão da build. Para cada item, selecione **Aprovado**, **Falhou** ou **Não testado**. Use texto simples na observação opcional, sem dados pessoais, identificadores, caminhos, logs ou credenciais. A validação de formato pode bloquear links e outros padrões, e a prévia permite conferir o conteúdo antes de compartilhar.

**Preparar prévia** monta o relatório com um identificador aleatório da sessão. Salve no aparelho para tentar depois ou selecione **Copiar e abrir Issue #10** após conferir o texto. O app copia o relatório e abre o destino fixo no navegador. Cole e publique manualmente após autenticar-se no GitHub. Verifique se o mesmo ID já está na Issue antes de repetir a postagem. Caso esteja offline, use **Recuperar último relatório local** na próxima tentativa. O relatório traz somente a duração observada e os resultados informados, sem contagem estimada de erros. O Head Coach verifica o comentário no ciclo de supervisão.

## Verificações do PR

No Linux com Godot 4.7.2, foram executadas preparação de pasta a partir do commit, importação, inicialização headless e verificação do relatório:

```sh
python tools/android-test/prepare.py /tmp/minimundos-android-check
godot --headless --path /tmp/minimundos-android-check --editor --import
godot --headless --path /tmp/minimundos-android-check --quit-after 10
godot --headless --path /tmp/minimundos-android-check --script res://owner_report_test.gd
```

O teste cobre geração e sanitização do texto, destino fixo, prévia, cancelamento, ID estável e gravação/recuperação local. A tentativa de exportar saiu com código 1 por falta dos templates Android, SDK e caminhos Android/Java configurados no Godot. Não houve APK neste ambiente. Assinatura, permissões efetivas, instalação, clipboard e navegador Android, orientação e toque físico ficam pendentes. Consulte os [requisitos oficiais de exportação Android](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_android.html).
