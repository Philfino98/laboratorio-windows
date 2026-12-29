# Ferramentas para usar no seu computador

Nada nesta pasta foi instalado ou executado no seu PC. Leia a linha da ferramenta antes de instalar.

## O que é cada uma

| Ferramenta | Finalidade | Requisitos | Permissões | Efeitos colaterais | Avaliação |
| --- | --- | --- | --- | --- | --- |
| CapFrameX 1.9.3 | Medir FPS, tempo de quadro e sensores durante o jogo | .NET 11 Desktop Runtime e Visual C++ | Administrador | Ao abrir, instala o driver PawnIO, que lê os sensores, mesmo na versão portátil. A versão instalada também registra uma camada Vulkan; a portátil pergunta antes | Use a versão portátil |
| PresentMon 2.6.1 | Gravar cada quadro em CSV, sem interface | Nenhum: um .exe | Administrador | Nenhum depois de fechar | A mais simples para comparar antes e depois |
| LibreHardwareMonitor 0.9.6 | Temperatura, energia e frequência | Nenhum: um .zip | Administrador | Usa um driver para ler sensores | Boa companhia para o PresentMon |
| WPR | Gravar um rastro do sistema para achar engasgos | Já vem no Windows | Administrador | Arquivo grande, de centenas de MB; o jogo fica mais lento enquanto grava | Só para investigar um problema |
| WPA | Abrir o rastro do WPR | Windows Performance Toolkit, parte do Windows ADK | Usuário comum para abrir | Nenhum | Junto com o WPR |
| Pester 5 | Testar os scripts com operações simuladas | PowerShell 5.1 ou 7 | Usuário comum | Instala um módulo do PowerShell | Obrigatório antes de publicar scripts |
| Packer | Construir a imagem do Windows sozinho | Hyper-V, Windows ADK (oscdimg) e cerca de 60 GB livres | Administrador | Cria e apaga uma máquina virtual | Funciona; exige Hyper-V |
| Vagrant | Ligar e descartar cópias da imagem | Hyper-V e a imagem do Packer | Administrador | Ocupa disco com cada cópia | Útil depois do Packer |
| AutomatedLab | Fazer o mesmo só com PowerShell | Hyper-V e a ISO | Administrador | Para falar com as máquinas, afrouxa a segurança do seu Windows: `TrustedHosts` vira `*`, o CredSSP passa a aceitar qualquer computador e `AllowEncryptionOracle` vai para 2. `Undo-LabHostRemoting` volta ao padrão | Não use no PC principal |
| Phoronix Test Suite | Repetir baterias de benchmark | PHP e Cygwin no Windows | Administrador | Baixa o PHP e o Cygwin por http, sem conferir os arquivos | Não use no PC principal |

**Hyper-V:** ligar o Hyper-V ativa o hipervisor do Windows o tempo todo, o que também mantém a segurança baseada em virtualização disponível. Em jogos isso pode custar alguns quadros. Com 8 GB de RAM, uma máquina virtual do Windows 11 deixa pouco para o resto. Por isso os testes deste laboratório rodam no GitHub.

## Medir um jogo

1. Baixe o PresentMon em https://github.com/GameTechDev/PresentMon/releases.
2. Abra o PowerShell como administrador nesta pasta.
3. A primeira linha libera scripts só nesta janela. Rode cinco vezes antes da mudança, cinco depois e mais cinco depois de desfazer, sempre na mesma cena:

```powershell
Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass
.\medicao\medir-jogo.ps1 -PresentMon .\PresentMon-2.6.1-x64.exe -Processo jogo.exe -Etapa antes
.\medicao\medir-jogo.ps1 -PresentMon .\PresentMon-2.6.1-x64.exe -Processo jogo.exe -Etapa depois
.\medicao\medir-jogo.ps1 -PresentMon .\PresentMon-2.6.1-x64.exe -Processo jogo.exe -Etapa volta
.\medicao\comparar.ps1 -Antes antes -Depois depois -Volta volta
```

A terceira etapa é o que separa ganho de coincidência: se o FPS não volta ao normal ao desfazer, não foi o ajuste. Em simulação com dois Windows iguais, a comparação só de antes e depois deu alarme falso em 3 de cada 100 vezes, e em mais da metade quando o computador esquentava ao longo do teste. Com a volta, caiu para 1 em 1.000.

O resultado só diz "melhorou" ou "piorou" quando a diferença passa do intervalo de 99% e de 1%.

Para analisar um rastro já gravado, troque a captura ao vivo por `-Etl arquivo.etl`.

## CapFrameX com o Claude

O CapFrameX traz um servidor MCP em `http://localhost:1337/mcp`. O README dele diz que o servidor vem ligado, mas no código da versão 1.9.3 ele vem desligado, e foi assim na máquina virtual. Para ligar: opções do CapFrameX, página Remote, "Enable MCP server", e reinicie o programa.

Ligado, ele não pede senha e aceita comandos que mudam a configuração. O arquivo `capframex/mcp-leitura.ps1` fica no meio: mostra ao Claude 42 ferramentas de consulta, bloqueia 18 que alteram algo ou iniciam capturas e avisa quando o servidor está desligado.

A ponte impede que o Claude mude algo sem a sua autorização, mas não tranca o servidor. No teste, ele aceitou um pedido que dizia vir de outra página da internet e estava aberto em todas as placas de rede. Desligue a opção quando terminar e negue o acesso se o Firewall perguntar.

Claude Code:

```powershell
claude mcp add --scope user capframex -- powershell.exe -NoProfile -ExecutionPolicy Bypass -File C:\laboratorio-windows\local\capframex\mcp-leitura.ps1
```

Claude Desktop: em Configurações, abra a página do aplicativo para computador, clique em "Manage" ao lado de Extensions, desça até "Local MCP servers" e escolha "Edit config". Acrescente e reinicie o aplicativo:

```json
"mcpServers": {
  "capframex": {
    "command": "powershell.exe",
    "args": ["-NoProfile", "-ExecutionPolicy", "Bypass", "-File", "C:\\laboratorio-windows\\local\\capframex\\mcp-leitura.ps1"]
  }
}
```

O README do CapFrameX sugere um item só com `url` para o Claude Desktop. O aplicativo ignora itens sem `command`, então use a forma acima.

Para liberar a captura depois, com a sua autorização, acrescente `-Permitir cfx_start_capture,cfx_stop_capture` no fim.

## Testar os scripts com o Pester

```powershell
Install-Module Pester -MinimumVersion 5.6 -Force -Scope CurrentUser
Invoke-Pester .\otimizacoes
```

Os testes conferem que nenhuma recomendação toca no Defender, Firewall, Windows Update, UAC, TPM ou Secure Boot, que toda mudança tem volta e que a volta devolve o valor que existia antes.
