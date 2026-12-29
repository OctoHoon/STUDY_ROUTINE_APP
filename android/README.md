# 안드로이드 출시 서명

플레이 스토어에 올릴 파일은 직접 만든 열쇠로 서명해야 합니다. 열쇠와 비밀번호는 저장소에 올리지 않습니다(`.gitignore`에 들어 있음).

1. 맥 터미널에서 열쇠를 만듭니다. 물어보는 비밀번호를 정하고 비밀번호 관리 앱에 적어 둡니다.

   ```
   keytool -genkey -v -keystore ~/haru-upload.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
   ```

2. `android/key.properties` 파일을 만듭니다. `storeFile`은 열쇠 파일의 전체 경로입니다.

   ```
   storePassword=정한 비밀번호
   keyPassword=정한 비밀번호
   keyAlias=upload
   storeFile=/Users/내이름/haru-upload.jks
   ```

3. `flutter build appbundle --release`로 만들면 `build/app/outputs/bundle/release/app-release.aab`가 나옵니다. 이 파일을 Play Console에 올립니다.

`haru-upload.jks`는 두 곳 이상에 따로 보관합니다. 플레이 앱 서명을 쓰면 잃어버려도 구글에 다시 등록을 부탁할 수 있지만 며칠이 걸립니다.
