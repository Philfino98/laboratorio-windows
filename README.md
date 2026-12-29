# Laboratório de otimização do Windows

Testa mudanças do Windows em máquinas virtuais descartáveis, compara com um Windows intocado e mostra só o que passa do ruído. Nada aqui altera o seu computador: os testes rodam no GitHub Actions.

## Pastas

| Pasta | O que tem |
| --- | --- |
| `auditoria/` | O que cada um dos 35 projetos altera, com arquivo e linha, e os extratores usados |
| `biblioteca/` | As 103 modificações classificadas, com comando, verificação e volta (`biblioteca.json`) |
| `planos/` | Um arquivo por experimento: quais braços, quantas rodadas, quanto esperar |
| `tratamentos/` | O que é aplicado em cada braço: projetos inteiros, perfis, ajustes isolados e os dois arquivos finais, `1-aplicar.bat` e `2-desfazer.bat` |
| `testes/` | Programas de medida que rodam dentro da máquina virtual |
| `vm/` | Cria, liga, mede e descarta as máquinas virtuais |
| `local/` | Ferramentas para usar no seu PC, só quando você decidir |

Os resultados ficam na branch `resultados`.

## Repetir ou criar um teste

1. Escolha ou copie um arquivo de `planos/`.
2. Escreva o nome dele em `planos/lote.json`, no campo `planos`.
3. Faça commit e push na branch `laboratorio`.
4. Acompanhe na aba Actions. O resultado aparece em `resultados`, na pasta `testes/<nome>`.

A base do Windows expira cinco dias depois de criada. Para recriar, rode o workflow `base` e troque `run_base` em `planos/lote.json` pelo número da execução.

## Como um teste funciona

1. Uma imagem limpa do Windows recebe as ferramentas e é desligada.
2. Cada braço vira uma cópia dessa imagem. O braço `controle` não recebe nenhuma mudança.
3. A mudança é aplicada, o Windows reinicia e assenta.
4. Os braços são ligados em ordem alternada, várias vezes. Cada ligação mede repouso, carga sintética, disco, rede e desligamento.
5. No fim, um exame confere atualização, antivírus, firewall, Loja, som, rede, busca e arquivos do sistema.

## Limites

Uma máquina virtual não mede FPS de jogo, placa de vídeo, atraso de entrada, temperatura nem planos de energia. Esses itens dependem de medição no computador real, com os scripts de `local/medicao`.
