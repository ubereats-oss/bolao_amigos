@echo off
setlocal

for /f "tokens=2 delims= " %%a in ('findstr "^version:" pubspec.yaml') do set FULLVER=%%a

git add .
git commit -m "release: Bolão com Colegas %FULLVER%"
git push colegas main

echo.
echo Push para Bolão com Colegas (%FULLVER%) concluído.
