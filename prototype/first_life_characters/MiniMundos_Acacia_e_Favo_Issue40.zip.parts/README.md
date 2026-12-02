# MiniMundos Acacia e Favo — pacote original

O ZIP original foi dividido em partes binárias consecutivas para a transferência ao GitHub.
As partes mantêm os bytes originais sem alterações.

- Arquivo reconstruído: MiniMundos_Acacia_e_Favo_Issue40.zip
- Tamanho esperado: 19.029.682 bytes
- SHA-256 esperado: a1e00f4a4db8d666c4c91b5df0ebc664865f75c1dcdb60276d9b94d6d62a6342
- Número de partes: 48, em ordem numérica.

Linux/macOS, dentro desta pasta:
cat part-* > ../MiniMundos_Acacia_e_Favo_Issue40.zip

Windows PowerShell, dentro desta pasta:
$parts = Get-ChildItem part-* | Sort-Object Name
$output = [System.IO.File]::Create("..\MiniMundos_Acacia_e_Favo_Issue40.zip")
try { foreach ($part in $parts) { $input = [System.IO.File]::OpenRead($part.FullName); try { $input.CopyTo($output) } finally { $input.Dispose() } } } finally { $output.Dispose() }

Após reconstruir, confira o tamanho e SHA-256 acima.
