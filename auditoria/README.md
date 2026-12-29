# Auditoria do código

Lista completa do que cada projeto altera no Windows, extraída do código-fonte em 28/12/2026.

- `alteracoes-unicas.csv`: 15.809 mudanças diferentes, cada uma contada uma vez, com os projetos que a aplicam e o valor usado por cada um.
- As colunas "padrão no Windows 11" e "padrão no Windows 10" trazem o valor lido em uma instalação limpa, dentro da máquina virtual, para 9.513 dessas mudanças. "não existe" significa que o Windows usa o comportamento padrão sem gravar o valor.
- `projetos/*.csv`: 42.637 ocorrências, com arquivo e linha.
- `ferramentas/`: os extratores usados. Eles leem os arquivos como texto e não executam nada dos projetos.

Para abrir uma linha no GitHub: `https://github.com/PROJETO/blob/COMMIT/ARQUIVO#LLINHA`.

| Projeto | Commit lido | Ocorrências | Mudanças únicas aplicadas |
| --- | --- | --- | --- |
| [Batlez/Batlez-Tweaks](projetos/Batlez__Batlez-Tweaks.csv) | [`d8eea761fc`](https://github.com/Batlez/Batlez-Tweaks/tree/d8eea761fc146fb2755835898ea6fa7a262fd21e) | 10.748 | 4.578 |
| [TairikuOokami/Windows](projetos/TairikuOokami__Windows.csv) | [`0d8be1396d`](https://github.com/TairikuOokami/Windows/tree/0d8be1396da4aa77c66017f42cfe32374c022d24) | 2.000 | 1.752 |
| [undergroundwires/privacy.sexy](projetos/undergroundwires__privacy.sexy.csv) | [`7b956f3d8c`](https://github.com/undergroundwires/privacy.sexy/tree/7b956f3d8c8b80bbb2b5d0f77912431bf98fdafb) | 1.964 | 1.656 |
| [FR33THYFR33THY/Ultimate](projetos/FR33THYFR33THY__Ultimate.csv) | [`a0a33a5707`](https://github.com/FR33THYFR33THY/Ultimate/tree/a0a33a57078434201f582b0db5107dcbb502292a) | 3.518 | 1.631 |
| [zoicware/ZOICWARE](projetos/zoicware__ZOICWARE.csv) | [`2363922c51`](https://github.com/zoicware/ZOICWARE/tree/2363922c51eeff9ce415e51ae4b8161174654082) | 5.014 | 1.601 |
| [Atlas-OS/Atlas](projetos/Atlas-OS__Atlas.csv) | [`b0b090c5eb`](https://github.com/Atlas-OS/Atlas/tree/b0b090c5ebb2b8c123bada1ebabd5adc829b03d1) | 2.754 | 1.178 |
| [QuakedK/Oneclick](projetos/QuakedK__Oneclick.csv) | [`a5f65f2b7f`](https://github.com/QuakedK/Oneclick/tree/a5f65f2b7f610f37874991cd41f034cfea925650) | 1.265 | 1.055 |
| [ancel1x/Ancels-Performance-Batch](projetos/ancel1x__Ancels-Performance-Batch.csv) | [`eb90980a9d`](https://github.com/ancel1x/Ancels-Performance-Batch/tree/eb90980a9dc7f889dcecb69db99ad9bcb896e949) | 985 | 919 |
| [meetrevision/playbook](projetos/meetrevision__playbook.csv) | [`c9cdbd1b7d`](https://github.com/meetrevision/playbook/tree/c9cdbd1b7d92666d4bffe67326cf1c8631eedef3) | 1.076 | 899 |
| [MemstechTips/Winhance](projetos/MemstechTips__Winhance.csv) | [`5c2b70091b`](https://github.com/MemstechTips/Winhance/tree/5c2b70091b70e5ab654055ad667cd2bf2b56d4fe) | 981 | 875 |
| [simeononsecurity/Windows-Optimize-Debloat](projetos/simeononsecurity__Windows-Optimize-Debloat.csv) | [`b3ba65c3dd`](https://github.com/simeononsecurity/Windows-Optimize-Debloat/tree/b3ba65c3ddc7254b76b8a9905d2d205663b6fb09) | 1.037 | 830 |
| [zoicware/RemoveWindowsAI](projetos/zoicware__RemoveWindowsAI.csv) | [`3f0703277f`](https://github.com/zoicware/RemoveWindowsAI/tree/3f0703277f8c7e1009291ae8030cb9cdb5416d30) | 980 | 757 |
| [hellzerg/optimizer](projetos/hellzerg__optimizer.csv) | [`0a955ec2d3`](https://github.com/hellzerg/optimizer/tree/0a955ec2d36c738336823278d0f81650b6fc9aaf) | 1.244 | 743 |
| [ionuttbara/windows-defender-remover](projetos/ionuttbara__windows-defender-remover.csv) | [`014363c9e5`](https://github.com/ionuttbara/windows-defender-remover/tree/014363c9e5cbf0f2752b95a6281dfb8d94c6812c) | 691 | 480 |
| [Raphire/Win11Debloat](projetos/Raphire__Win11Debloat.csv) | [`629793c0ce`](https://github.com/Raphire/Win11Debloat/tree/629793c0ce840f21b7dbe7b649e604ab04b85fcb) | 834 | 467 |
| [thedogecraft/sparkle](projetos/thedogecraft__sparkle.csv) | [`83dfcdf93c`](https://github.com/thedogecraft/sparkle/tree/83dfcdf93c8961e6bf96f2ef767cf3ac33f85696) | 862 | 448 |
| [ChrisTitusTech/winutil](projetos/ChrisTitusTech__winutil.csv) | [`aae45786e5`](https://github.com/ChrisTitusTech/winutil/tree/aae45786e58737aa1eb8d6694d20100178a07895) | 628 | 422 |
| [UnLovedCookie/CoutX](projetos/UnLovedCookie__CoutX.csv) | [`4f42f72ab0`](https://github.com/UnLovedCookie/CoutX/tree/4f42f72ab0395f300590180408602fabda0d76ff) | 402 | 355 |
| [LeDragoX/Win-Debloat-Tools](projetos/LeDragoX__Win-Debloat-Tools.csv) | [`9de201e088`](https://github.com/LeDragoX/Win-Debloat-Tools/tree/9de201e088785e4c94d011e425ff544e92acd092) | 585 | 341 |
| [HotCakeX/Harden-Windows-Security](projetos/HotCakeX__Harden-Windows-Security.csv) | [`ca86dde17a`](https://github.com/HotCakeX/Harden-Windows-Security/tree/ca86dde17aeb8a733435857dbdfabc3fe72df422) | 288 | 282 |
| [farag2/Sophia-Script-for-Windows](projetos/farag2__Sophia-Script-for-Windows.csv) | [`e5f22e74d1`](https://github.com/farag2/Sophia-Script-for-Windows/tree/e5f22e74d102d3653c27351e166dbadafc5e73a5) | 1.776 | 251 |
| [meetrevision/revision-tool](projetos/meetrevision__revision-tool.csv) | [`5fc8a0bc86`](https://github.com/meetrevision/revision-tool/tree/5fc8a0bc86d1fc953fa58253270a780e10fe05dd) | 383 | 218 |
| [djdallmann/GamingPCSetup](projetos/djdallmann__GamingPCSetup.csv) | [`d2ac7d6784`](https://github.com/djdallmann/GamingPCSetup/tree/d2ac7d678479339edd4d1b1aa34adbca0a51dc74) | 246 | 208 |
| [ntdevlabs/tiny11builder](projetos/ntdevlabs__tiny11builder.csv) | [`38f7ab6b1f`](https://github.com/ntdevlabs/tiny11builder/tree/38f7ab6b1f177098c026a19b73ec84bca9c4b874) | 248 | 161 |
| [NicholasBly/Windows-11-Latency-Optimization](projetos/NicholasBly__Windows-11-Latency-Optimization.csv) | [`159fc35999`](https://github.com/NicholasBly/Windows-11-Latency-Optimization/tree/159fc3599947add8c6a906c9d03771ccea1e07ee) | 267 | 147 |
| [AlchemyTweaks/Verified-Tweaks](projetos/AlchemyTweaks__Verified-Tweaks.csv) | [`a95dd38d30`](https://github.com/AlchemyTweaks/Verified-Tweaks/tree/a95dd38d308a3566335e3b81649d1e53a3850749) | 330 | 145 |
| [BoringBoredom/PC-Optimization-Hub](projetos/BoringBoredom__PC-Optimization-Hub.csv) | [`15068478ee`](https://github.com/BoringBoredom/PC-Optimization-Hub/tree/15068478eee6b9f5d18bce9f7a292f9a73313746) | 137 | 137 |
| [Marvin700/Windows_Optimisation_Pack](projetos/Marvin700__Windows_Optimisation_Pack.csv) | [`80e3d537c5`](https://github.com/Marvin700/Windows_Optimisation_Pack/tree/80e3d537c5a78216156cc8bc23dce1e83507c487) | 172 | 134 |
| [valleyofdoom/PC-Tuning](projetos/valleyofdoom__PC-Tuning.csv) | [`d991648532`](https://github.com/valleyofdoom/PC-Tuning/tree/d991648532e44fe80175c3ec4916e92fdd661250) | 244 | 133 |
| [builtbybel/Winslop](projetos/builtbybel__Winslop.csv) | [`cc705d4e08`](https://github.com/builtbybel/Winslop/tree/cc705d4e08d22446deffc7ea403b740a037579fb) | 369 | 130 |
| [denis-g/windows10-latency-optimization](projetos/denis-g__windows10-latency-optimization.csv) | [`0adb39f923`](https://github.com/denis-g/windows10-latency-optimization/tree/0adb39f923700452399a2c6daf847e0f629b4bbf) | 336 | 111 |
| [nohuto/win-config](projetos/nohuto__win-config.csv) | [`6d1ad5d537`](https://github.com/nohuto/win-config/tree/6d1ad5d53736c9252528e7d4035217f168507130) | 132 | 106 |
| [auraside/HoneCtrl](projetos/auraside__HoneCtrl.csv) | [`440c4305cd`](https://github.com/auraside/HoneCtrl/tree/440c4305cd490a0319f51614a77715a6ad8f0977) | 94 | 94 |
| [builtbybel/FlyOOBE](projetos/builtbybel__FlyOOBE.csv) | [`3ea0acf3d2`](https://github.com/builtbybel/FlyOOBE/tree/3ea0acf3d2c9cb08acf3690eaa4e643b384b8fef) | 46 | 14 |
| [valleyofdoom/service-list-builder](projetos/valleyofdoom__service-list-builder.csv) | [`b3318ec25e`](https://github.com/valleyofdoom/service-list-builder/tree/b3318ec25ed2b4265090f11c49be3e1455974ba4) | 1 | 1 |

## Limites

- A extração lê comandos escritos no código. Valores montados durante a execução aparecem com o nome da variável entre `⟨ ⟩`.
- Código que baixa e executa outro projeto aparece como download; o conteúdo do outro projeto não é repetido aqui.
- Arquivos de teste, de tradução e cópias para outras edições do Windows ficaram fora.
