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
  defaultConfig { applicationId 'tech.aureno.nexora'; minSdk 24; targetSdk 34; versionCode 2; versionName '2.1' }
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
import android.content.*;
import android.net.Uri;
import android.os.*;
import android.provider.MediaStore;
import android.speech.RecognizerIntent;
import android.util.Base64;
import android.webkit.*;
import android.widget.Toast;
import java.io.OutputStream;
import java.util.ArrayList;
import org.json.JSONObject;
public class MainActivity extends Activity {
  private static final String SITE = "https://aurenotech.github.io/aureno-store/nexora/";
  private WebView w;
  private ValueCallback<Uri[]> files;
  @Override protected void onCreate(Bundle b) {
    super.onCreate(b);
    w = new WebView(this);
    w.setBackgroundColor(0xff0b0a14);
    w.getSettings().setJavaScriptEnabled(true);
    w.getSettings().setDomStorageEnabled(true);
    w.getSettings().setUserAgentString(w.getSettings().getUserAgentString() + " NexoraApp");
    w.setWebViewClient(new WebViewClient() {
      @Override public boolean shouldOverrideUrlLoading(WebView v, WebResourceRequest r) {
        Uri u = r.getUrl();
        if (!r.isForMainFrame()) return false;
        if (u.toString().startsWith(SITE)) return false;
        try {
          if ("nx".equals(u.getScheme())) command(u);
          else startActivity(new Intent(Intent.ACTION_VIEW, u));
        } catch (Exception e) { say("N\u00e3o foi poss\u00edvel fazer isso neste telem\u00f3vel"); }
        return true;
      }
    });
    w.setWebChromeClient(new WebChromeClient() {
      @Override public boolean onShowFileChooser(WebView v, ValueCallback<Uri[]> cb, FileChooserParams p) {
        if (files != null) files.onReceiveValue(null);
        files = cb;
        try { startActivityForResult(p.createIntent(), 1); }
        catch (Exception e) { files = null; return false; }
        return true;
      }
    });
    w.loadUrl(SITE);
    setContentView(w);
  }
  private void say(String t) { Toast.makeText(this, t, Toast.LENGTH_SHORT).show(); }
  private void command(Uri u) throws Exception {
    String cmd = u.getHost(), d = u.getQueryParameter("d");
    if ("voz".equals(cmd)) {
      Intent i = new Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH);
      i.putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM);
      startActivityForResult(i, 2);
    } else if ("copiar".equals(cmd)) {
      ((ClipboardManager) getSystemService(CLIPBOARD_SERVICE)).setPrimaryClip(ClipData.newPlainText("Nexora", d));
      say("Copiado");
    } else if ("salvar".equals(cmd)) {
      if (Build.VERSION.SDK_INT < 29) { say("Guardar ficheiros precisa do Android 10 ou mais recente"); return; }
      boolean img = d.startsWith("data:image/");
      byte[] bytes = img ? Base64.decode(d.substring(d.indexOf(',') + 1), Base64.DEFAULT)
          : Uri.decode(d.substring(d.indexOf(',') + 1)).getBytes("UTF-8");
      ContentValues v = new ContentValues();
      v.put(MediaStore.Downloads.DISPLAY_NAME, img ? "nexora.jpg" : "nexora.html");
      v.put(MediaStore.Downloads.MIME_TYPE, img ? "image/jpeg" : "text/html");
      Uri out = getContentResolver().insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, v);
      try (OutputStream o = getContentResolver().openOutputStream(out)) { o.write(bytes); }
      say("Guardado em Transfer\u00eancias");
    }
  }
  @Override protected void onActivityResult(int req, int res, Intent data) {
    if (req == 1 && files != null) {
      files.onReceiveValue(WebChromeClient.FileChooserParams.parseResult(res, data));
      files = null;
    } else if (req == 2 && res == RESULT_OK && data != null) {
      ArrayList<String> r = data.getStringArrayListExtra(RecognizerIntent.EXTRA_RESULTS);
      if (r != null && !r.isEmpty()) w.evaluateJavascript("nxVoz(" + JSONObject.quote(r.get(0)) + ")", null);
    }
  }
}
EOF
(cd build-nexora && gradle assembleRelease --no-daemon)
cp build-nexora/app/build/outputs/apk/release/app-release.apk Nexora-IA.apk
gh release create nexora-v2 Nexora-IA.apk --title 'Nexora IA 2.1' --notes 'Nexora IA' --latest=false || gh release upload nexora-v2 Nexora-IA.apk --clobber
