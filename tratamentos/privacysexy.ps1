Set-Location C:\trat\projetos\privacysexy
cmd.exe /d /c 'padrao.bat < nul > C:\lab\privacysexy.txt 2>&1'
"privacy.sexy terminou com $LASTEXITCODE"
Get-Content C:\lab\privacysexy.txt
