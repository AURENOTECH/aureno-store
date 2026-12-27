#!/bin/bash
set +e
bash nexora/build.sh > /tmp/loja.log 2>&1
rc=$?
grep -E -A8 "error:|What went wrong|FAILED|Exception" /tmp/loja.log | head -n 60 > loja/log.txt
echo "rc=$rc" >> loja/log.txt
git config user.name github-actions
git config user.email github-actions@users.noreply.github.com
git add loja/log.txt
git commit -m "Registo da compilacao" && git push
exit $rc
set -e
M=build-apk/app/src/main
mkdir -p $M/java/tech/aureno/sombra $M/assets $M/res/drawable-nodpi
python3 - <<'PY'
# make_icon
import zlib,struct
def inside(x,y,cx,cy,r): return (x-cx)**2+(y-cy)**2<=r*r
rows=bytearray()
for y in range(512):
    rows.append(0)
    for x in range(512):
        c=(11,10,20)
        if inside(x,y,310,300,112): c=(255,77,109)
        if inside(x,y,310,300,98): c=(0,0,0)
        if inside(x,y,200,220,112): c=(255,255,255)
        if inside(x,y,200,220,98): c=(123,97,255)
        if inside(x,y,375,125,40): c=(255,211,77)
        rows.extend(c)
def chunk(t,d): return struct.pack('>I',len(d))+t+d+struct.pack('>I',zlib.crc32(t+d)&0xffffffff)
open('sombra/icon.png','wb').write(b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',struct.pack('>IIBBBBB',512,512,8,2,0,0,0))+chunk(b'IDAT',zlib.compress(bytes(rows),9))+chunk(b'IEND',b''))
PY
git config user.name github-actions
git config user.email github-actions@users.noreply.github.com
git add sombra/icon.png
git diff --cached --quiet || (git commit -m "Icone do Sombra Fujona" && git push)
cp sombra/index.html $M/assets/
cp sombra/icon.png $M/res/drawable-nodpi/icon.png
cat > build-apk/settings.gradle <<'EOF'
pluginManagement { repositories { google(); mavenCentral(); gradlePluginPortal() } }
dependencyResolutionManagement { repositories { google(); mavenCentral() } }
include ':app'
EOF
cat > build-apk/app/build.gradle <<'EOF'
plugins { id 'com.android.application' version '8.5.2' }
android {
  namespace 'tech.aureno.sombra'
  compileSdk 34
  defaultConfig { applicationId 'tech.aureno.sombra'; minSdk 24; targetSdk 34; versionCode 2; versionName '1.1' }
  buildTypes { release { signingConfig signingConfigs.debug } }
}
EOF
cat > $M/AndroidManifest.xml <<'EOF'
<manifest xmlns:android="http://schemas.android.com/apk/res/android">
  <application android:label="Sombra Fujona" android:icon="@drawable/icon">
    <activity android:name=".MainActivity" android:exported="true" android:screenOrientation="portrait"
        android:configChanges="orientation|screenSize|keyboardHidden"
        android:theme="@android:style/Theme.Black.NoTitleBar.Fullscreen">
      <intent-filter>
        <action android:name="android.intent.action.MAIN"/>
        <category android:name="android.intent.category.LAUNCHER"/>
      </intent-filter>
    </activity>
  </application>
</manifest>
EOF
cat > $M/java/tech/aureno/sombra/MainActivity.java <<'EOF'
package tech.aureno.sombra;
import android.app.Activity;
import android.os.Bundle;
import android.webkit.WebView;
public class MainActivity extends Activity {
  private WebView w;
  @Override protected void onCreate(Bundle b) {
    super.onCreate(b);
    w = new WebView(this);
    w.getSettings().setJavaScriptEnabled(true);
    w.getSettings().setDomStorageEnabled(true);
    w.loadUrl("file:///android_asset/index.html");
    setContentView(w);
  }
  @Override protected void onPause() { super.onPause(); w.onPause(); }
  @Override protected void onResume() { super.onResume(); w.onResume(); }
}
EOF
(cd build-apk && gradle assembleRelease --no-daemon)
cp build-apk/app/build/outputs/apk/release/app-release.apk Sombra-Fujona.apk
# --latest=false mantem o download do Nexora IA a funcionar
gh release create sombra-v1 Sombra-Fujona.apk --title 'Sombra Fujona 1.0' --notes 'Jogo para Android' --latest=false || gh release upload sombra-v1 Sombra-Fujona.apk --clobber
