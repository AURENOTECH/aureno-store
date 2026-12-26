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
echo 'android.useAndroidX=true' > build-loja/gradle.properties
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
  defaultConfig { applicationId 'tech.aureno.store'; minSdk 24; targetSdk 34; versionCode 3; versionName '1.2' }
  flavorDimensions 'modo'
  productFlavors {
    real { dimension 'modo'; manifestPlaceholders = [adApp: 'ca-app-pub-5026982281882259~9071341978', label: 'Aureno Store']; resValue 'string', 'ad_unit', 'ca-app-pub-5026982281882259/8935931405' }
    teste { dimension 'modo'; applicationIdSuffix '.teste'; manifestPlaceholders = [adApp: 'ca-app-pub-3940256099942544~3347511713', label: 'Aureno Store Teste']; resValue 'string', 'ad_unit', 'ca-app-pub-3940256099942544/9257395921' }
  }
  buildTypes { release { signingConfig signingConfigs.debug } }
}
dependencies { implementation 'com.google.android.gms:play-services-ads:23.6.0' }
EOF
cat > $M/AndroidManifest.xml <<'EOF'
<manifest xmlns:android="http://schemas.android.com/apk/res/android">
  <uses-permission android:name="android.permission.INTERNET"/>
  <uses-permission android:name="android.permission.REQUEST_INSTALL_PACKAGES"/>
  <application android:label="${label}" android:icon="@drawable/icon">
    <meta-data android:name="com.google.android.gms.ads.APPLICATION_ID" android:value="${adApp}"/>
    <activity android:name=".MainActivity" android:exported="true" android:launchMode="singleTop"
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
import android.app.*;
import android.content.*;
import android.content.pm.PackageInstaller;
import android.net.Uri;
import android.os.*;
import android.provider.Settings;
import android.webkit.*;
import com.google.android.gms.ads.AdRequest;
import com.google.android.gms.ads.LoadAdError;
import com.google.android.gms.ads.MobileAds;
import com.google.android.gms.ads.appopen.AppOpenAd;
import android.widget.ProgressBar;
import android.widget.Toast;
import java.io.*;
import java.net.HttpURLConnection;
import java.net.URL;
public class MainActivity extends Activity {
  private static final String SITE = "https://aurenotech.github.io/aureno-store/";
  private static final String APKS = "https://github.com/AURENOTECH/aureno-store/releases/";
  private static final String RESULT = "tech.aureno.store.RESULT";
  private WebView w;
  private boolean busy;
  @Override protected void onCreate(Bundle b) {
    super.onCreate(b);
    w = new WebView(this);
    w.getSettings().setJavaScriptEnabled(true);
    w.getSettings().setDomStorageEnabled(true);
    w.setWebViewClient(new WebViewClient() {
      @Override public boolean shouldOverrideUrlLoading(WebView v, WebResourceRequest r) {
        Uri u = r.getUrl();
        String s = u.toString();
        if (!r.isForMainFrame() || s.startsWith(SITE)) return false;
        if (s.startsWith(APKS) && s.endsWith(".apk")) { install(s); return true; }
        try { startActivity(new Intent(Intent.ACTION_VIEW, u)); } catch (Exception e) { }
        return true;
      }
    });
    w.loadUrl(SITE);
    setContentView(w);
    MobileAds.initialize(this);
    final long start = SystemClock.elapsedRealtime();
    AppOpenAd.load(this, getString(R.string.ad_unit), new AdRequest.Builder().build(), new AppOpenAd.AppOpenAdLoadCallback() {
      @Override public void onAdLoaded(AppOpenAd ad) {
        if (!busy && !isFinishing() && SystemClock.elapsedRealtime() - start < 6000) ad.show(MainActivity.this);
      }
      @Override public void onAdFailedToLoad(LoadAdError e) { }
    });
  }
  private void say(String t) { Toast.makeText(this, t, Toast.LENGTH_LONG).show(); }
  private void install(final String link) {
    if (busy) return;
    if (Build.VERSION.SDK_INT >= 26 && !getPackageManager().canRequestPackageInstalls()) {
      say("Permita instalar pela Aureno Store e toque em Instalar outra vez");
      startActivity(new Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES, Uri.parse("package:" + getPackageName())));
      return;
    }
    busy = true;
    final ProgressBar bar = new ProgressBar(this, null, android.R.attr.progressBarStyleHorizontal);
    bar.setMax(100);
    bar.setPadding(48, 24, 48, 24);
    final AlertDialog dlg = new AlertDialog.Builder(this).setTitle("A descarregar\u2026").setView(bar).setCancelable(false).show();
    new Thread(() -> {
      PackageInstaller pi = getPackageManager().getPackageInstaller();
      int id = -1;
      try {
        HttpURLConnection c = (HttpURLConnection) new URL(link).openConnection();
        c.setConnectTimeout(20000);
        c.setReadTimeout(30000);
        if (c.getResponseCode() != 200) throw new IOException("HTTP " + c.getResponseCode());
        long total = c.getContentLength(), done = 0;
        id = pi.createSession(new PackageInstaller.SessionParams(PackageInstaller.SessionParams.MODE_FULL_INSTALL));
        try (PackageInstaller.Session ses = pi.openSession(id)) {
          try (InputStream in = c.getInputStream(); OutputStream out = ses.openWrite("app", 0, total > 0 ? total : -1)) {
            byte[] buf = new byte[65536];
            int n;
            while ((n = in.read(buf)) > 0) {
              out.write(buf, 0, n);
              done += n;
              if (total > 0) { final int p = (int) (done * 100 / total); runOnUiThread(() -> bar.setProgress(p)); }
            }
            ses.fsync(out);
          }
          Intent i = new Intent(this, MainActivity.class).setAction(RESULT);
          int flags = PendingIntent.FLAG_UPDATE_CURRENT | (Build.VERSION.SDK_INT >= 31 ? PendingIntent.FLAG_MUTABLE : 0);
          ses.commit(PendingIntent.getActivity(this, id, i, flags).getIntentSender());
        }
      } catch (Exception e) {
        if (id >= 0) try { pi.abandonSession(id); } catch (Exception x) { }
        runOnUiThread(() -> say("Falhou o download. Verifique a internet e tente outra vez."));
      }
      runOnUiThread(() -> { busy = false; if (!isDestroyed()) dlg.dismiss(); });
    }).start();
  }
  @SuppressWarnings("deprecation")
  @Override protected void onNewIntent(Intent i) {
    super.onNewIntent(i);
    if (!RESULT.equals(i.getAction())) return;
    int s = i.getIntExtra(PackageInstaller.EXTRA_STATUS, PackageInstaller.STATUS_FAILURE);
    if (s == PackageInstaller.STATUS_PENDING_USER_ACTION) {
      Intent ask = (Intent) i.getParcelableExtra(Intent.EXTRA_INTENT);
      if (ask != null) startActivity(ask);
    } else if (s == PackageInstaller.STATUS_SUCCESS) say("Instalado");
    else if (s != PackageInstaller.STATUS_FAILURE_ABORTED) say("N\u00e3o instalou. Se j\u00e1 tem uma vers\u00e3o antiga, desinstale-a primeiro.");
  }
  @Override public void onBackPressed() { if (w.canGoBack()) w.goBack(); else super.onBackPressed(); }
}
EOF
(cd build-loja && gradle assembleRelease --no-daemon)
cp build-loja/app/build/outputs/apk/real/release/app-real-release.apk Aureno-Store.apk
cp build-loja/app/build/outputs/apk/teste/release/app-teste-release.apk Aureno-Store-teste.apk
gh release create store-v1 Aureno-Store.apk --title 'Aureno Store 1.0' --notes 'Aplicativo da loja' --latest=false || gh release upload store-v1 Aureno-Store.apk --clobber
gh release upload store-v1 Aureno-Store-teste.apk --clobber
