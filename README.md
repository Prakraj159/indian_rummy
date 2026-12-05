# Indian Rummy (Flutter) - Android + Windows

## Android
1. flutter create rummy_app
2. Replace rummy_app/lib with this lib/
3. flutter run

## Windows .exe (option A: build on your PC)
Needs Flutter 3.16+ and Visual Studio 2022 with "Desktop development with C++".
1. flutter create --platforms=windows rummy_app
2. Replace rummy_app/lib with this lib/
3. cd rummy_app && flutter build windows --release
4. Output: build\windows\x64\runner\Release\indian_rummy.exe
   (keep the whole Release folder together: exe + dlls + data)

## Windows .exe (option B: free cloud build, nothing to install)
1. Create a GitHub repo and push this folder's contents (lib/ and .github/ at the repo root), branch "main".
2. Open the repo's Actions tab -> "Build Windows exe" -> wait ~5-8 min.
3. Download the "indian-rummy-windows" artifact, unzip, run indian_rummy.exe.
