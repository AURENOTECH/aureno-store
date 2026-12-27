#!/bin/bash
set -e
M=build-nexora/app/src/main
mkdir -p $M/java/tech/aureno/nexora $M/res/drawable-nodpi
export ICON=$M/res/drawable-nodpi/icon.png
python3 - <<'PY'
import os,zlib,struct,math
N=432
rows=bytearray()
for y in range(N):
    rows.append(0)
    for x in range(N):
        d=math.hypot(x-216,y-216)/150
        k=(x-66)/300
        c=(6,3,26)
        if d<=1:
            w=max(0,1-d*1.4)
            base=(int(170-136*k),int(92+103*k),int(246+9*k))
            c=tuple(max(0,min(255,int(b+(255-b)*w))) for b in base)
        rows.extend(c)
def chunk(t,d): return struct.pack('>I',len(d))+t+d+struct.pack('>I',zlib.crc32(t+d)&0xffffffff)
open(os.environ['ICON'],'wb').write(b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',struct.pack('>IIBBBBB',N,N,8,2,0,0,0))+chunk(b'IDAT',zlib.compress(bytes(rows),9))+chunk(b'IEND',b''))
PY
cat > build-nexora/settings.gradle <<'EOF'
pluginManagement { repositories { google(); mavenCentral(); gradlePluginPortal() } }
dependencyResolutionManagement { repositories { google(); mavenCentral() } }
include ':app'
EOF
cat > build-nexora/app/build.gradle <<'EOF'
plugins { id 'com.android.application' version '8.5.2' }
android {
  namespace 'tech.aureno.nexora'
  compileSdk 34
  defaultConfig { applicationId 'tech.aureno.nexora'; minSdk 24; targetSdk 34; versionCode 1; versionName '2.0' }
  buildTypes { release { signingConfig signingConfigs.debug } }
}
EOF
cat > $M/AndroidManifest.xml <<'EOF'
<manifest xmlns:android="http://schemas.android.com/apk/res/android">
  <uses-permission android:name="android.permission.INTERNET"/>
  <application android:label="Nexora IA" android:icon="@drawable/icon">
    <activity android:name=".MainActivity" android:exported="true" android:windowSoftInputMode="adjustResize"
        android:configChanges="orientation|screenSize|keyboardHidden"
        android:theme="@android:style/Theme.DeviceDefault.NoActionBar">
      <intent-filter>
        <action android:name="android.intent.action.MAIN"/>
        <category android:name="android.intent.category.LAUNCHER"/>
      </intent-filter>
    </activity>
  </application>
</manifest>
EOF
cat > $M/java/tech/aureno/nexora/MainActivity.java <<'EOF'
package tech.aureno.nexora;
import android.app.Activity;
import android.os.Bundle;
import android.webkit.*;
public class MainActivity extends Activity {
  private WebView w;
  @Override protected void onCreate(Bundle b) {
    super.onCreate(b);
    w = new WebView(this);
    w.getSettings().setJavaScriptEnabled(true);
    w.getSettings().setDomStorageEnabled(true);
    w.setWebViewClient(new WebViewClient());
    w.loadUrl("https://aurenotech.github.io/aureno-store/nexora/");
    setContentView(w);
  }
}
EOF
(cd build-nexora && gradle assembleRelease --no-daemon)
cp build-nexora/app/build/outputs/apk/release/app-release.apk Nexora-IA.apk
gh release create nexora-v2 Nexora-IA.apk --title 'Nexora IA 2.0' --notes 'Nexora IA' --latest=false || gh release upload nexora-v2 Nexora-IA.apk --clobber
