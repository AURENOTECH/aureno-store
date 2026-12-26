#!/bin/bash
set -e
M=build-loja/app/src/main
mkdir -p $M/java/tech/aureno/store $M/res/drawable-nodpi
export ICON=$M/res/drawable-nodpi/icon.png
python3 - <<'PY'
import os,zlib,struct
N=432
rows=bytearray()
for y in range(N):
    rows.append(0)
    for x in range(N):
        k=(x+y)/(2*N)
        c=(int(34+90*k),int(195-137*k),int(255-18*k))
        if 90<=y<=345:
            half=(y-90)*0.47
            d=abs(x-216)
            if d<=half+4 and d>=half-52: c=(255,255,255)
        rows.extend(c)
def chunk(t,d): return struct.pack('>I',len(d))+t+d+struct.pack('>I',zlib.crc32(t+d)&0xffffffff)
open(os.environ['ICON'],'wb').write(b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',struct.pack('>IIBBBBB',N,N,8,2,0,0,0))+chunk(b'IDAT',zlib.compress(bytes(rows),9))+chunk(b'IEND',b''))
PY
cat > build-loja/settings.gradle <<'EOF'
pluginManagement { repositories { google(); mavenCentral(); gradlePluginPortal() } }
dependencyResolutionManagement { repositories { google(); mavenCentral() } }
include ':app'
EOF
cat > build-loja/app/build.gradle <<'EOF'
plugins { id 'com.android.application' version '8.5.2' }
android {
  namespace 'tech.aureno.store'
  compileSdk 34
  defaultConfig { applicationId 'tech.aureno.store'; minSdk 24; targetSdk 34; versionCode 1; versionName '1.0' }
  buildTypes { release { signingConfig signingConfigs.debug } }
}
EOF
cat > $M/AndroidManifest.xml <<'EOF'
<manifest xmlns:android="http://schemas.android.com/apk/res/android">
  <uses-permission android:name="android.permission.INTERNET"/>
  <application android:label="Aureno Store" android:icon="@drawable/icon">
    <activity android:name=".MainActivity" android:exported="true"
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
cat > $M/java/tech/aureno/store/MainActivity.java <<'EOF'
package tech.aureno.store;
import android.app.Activity;
import android.content.Intent;
import android.net.Uri;
import android.os.Bundle;
import android.webkit.*;
public class MainActivity extends Activity {
  private static final String SITE = "https://aurenotech.github.io/aureno-store/";
  private WebView w;
  @Override protected void onCreate(Bundle b) {
    super.onCreate(b);
    w = new WebView(this);
    w.getSettings().setJavaScriptEnabled(true);
    w.getSettings().setDomStorageEnabled(true);
    w.setWebViewClient(new WebViewClient() {
      @Override public boolean shouldOverrideUrlLoading(WebView v, WebResourceRequest r) {
        Uri u = r.getUrl();
        if (!r.isForMainFrame() || u.toString().startsWith(SITE)) return false;
        try { startActivity(new Intent(Intent.ACTION_VIEW, u)); } catch (Exception e) { }
        return true;
      }
    });
    w.loadUrl(SITE);
    setContentView(w);
  }
  @Override public void onBackPressed() { if (w.canGoBack()) w.goBack(); else super.onBackPressed(); }
}
EOF
(cd build-loja && gradle assembleRelease --no-daemon)
cp build-loja/app/build/outputs/apk/release/app-release.apk Aureno-Store.apk
gh release create store-v1 Aureno-Store.apk --title 'Aureno Store 1.0' --notes 'Aplicativo da loja' --latest=false || gh release upload store-v1 Aureno-Store.apk --clobber
