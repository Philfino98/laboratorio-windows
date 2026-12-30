@echo off
cd /d "%~dp0"
set "CSC=%SystemRoot%\Microsoft.NET\Framework64\v4.0.30319\csc.exe"
if not exist "%CSC%" set "CSC=%SystemRoot%\Microsoft.NET\Framework\v4.0.30319\csc.exe"
if not exist "%CSC%" (
  echo Nao achei o compilador do .NET Framework 4 neste Windows.
  if /i not "%~1"=="/silencioso" pause
  exit /b 1
)
"%CSC%" /nologo /codepage:65001 /target:winexe /platform:anycpu /optimize+ /out:Arranque.exe /win32icon:arranque.ico /win32manifest:arranque.manifest /resource:arranque.ico,arranque.ico /r:System.dll /r:System.Core.dll /r:System.Drawing.dll /r:System.Windows.Forms.dll /r:System.Xml.dll /r:System.Xml.Linq.dll /r:Microsoft.CSharp.dll *.cs
if errorlevel 1 (
  echo A compilacao parou por causa do erro acima.
) else (
  echo Pronto: Arranque.exe
)
if /i not "%~1"=="/silencioso" pause
