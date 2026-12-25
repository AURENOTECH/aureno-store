#!/bin/bash
set -e
M=build-apk/app/src/main
mkdir -p $M/java/tech/aureno/sombra $M/assets $M/res/drawable-nodpi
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
  defaultConfig { applicationId 'tech.aureno.sombra'; minSdk 24; targetSdk 34; versionCode 1; versionName '1.0' }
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
