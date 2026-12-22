#!/bin/bash
set -e
D=android; W=$D/app/src/main/assets/www
mkdir -p $D/app/src/main/java/com/perfume/shop $W $D/app/src/main/res/mipmap-xxxhdpi $D/app/src/main/res/xml
cp index.html products.json $W/; for f in $(grep -o "\"image\": *\"[^\"]*\"" products.json | sed "s/.*: *\"//;s/\"$//"); do mkdir -p $W/$(dirname $f); cp $f $W/$f 2>/dev/null || true; done; cp icon-192.png $D/app/src/main/res/mipmap-xxxhdpi/ic_launcher.png
cat > $D/settings.gradle <<'EOF_X'
pluginManagement { repositories { google(); mavenCentral(); gradlePluginPortal() } }
dependencyResolutionManagement { repositories { google(); mavenCentral() } }
rootProject.name = "PerfumeShop"
include ':app'
EOF_X
cat > $D/build.gradle <<'EOF_X'
plugins { id 'com.android.application' version '8.5.2' apply false }
EOF_X
cat > $D/gradle.properties <<'EOF_X'
android.useAndroidX=true
EOF_X
cat > $D/app/build.gradle <<'EOF_X'
plugins { id 'com.android.application' }
android {
    namespace 'com.perfume.shop'
    compileSdk 34
    defaultConfig { applicationId 'com.perfume.shop'; minSdk 21; targetSdk 34; versionCode 1; versionName '1.0' }
    compileOptions { sourceCompatibility JavaVersion.VERSION_17; targetCompatibility JavaVersion.VERSION_17 }
}
dependencies { implementation 'androidx.webkit:webkit:1.11.0' }
EOF_X
cat > $D/app/src/main/AndroidManifest.xml <<'EOF_X'
<manifest xmlns:android="http://schemas.android.com/apk/res/android">
  <uses-permission android:name="android.permission.INTERNET"/>
  <queries><package android:name="com.whatsapp"/><package android:name="com.whatsapp.w4b"/></queries>
  <application android:label="عطوري" android:icon="@mipmap/ic_launcher" android:theme="@android:style/Theme.DeviceDefault.NoActionBar">
    <activity android:name=".MainActivity" android:exported="true" android:configChanges="orientation|screenSize|keyboardHidden">
      <intent-filter><action android:name="android.intent.action.MAIN"/><category android:name="android.intent.category.LAUNCHER"/></intent-filter>
    </activity>
    <provider android:name="androidx.core.content.FileProvider" android:authorities="com.perfume.shop.files" android:exported="false" android:grantUriPermissions="true">
      <meta-data android:name="android.support.FILE_PROVIDER_PATHS" android:resource="@xml/file_paths"/>
    </provider>
  </application>
</manifest>
EOF_X
cat > $D/app/src/main/res/xml/file_paths.xml <<'EOF_X'
<paths><cache-path name="share" path="share/"/></paths>
EOF_X
cat > $D/app/src/main/java/com/perfume/shop/MainActivity.java <<'EOF_X'
package com.perfume.shop;
import android.app.Activity; import android.content.Intent; import android.net.Uri; import android.os.Bundle;
import android.webkit.*; import androidx.core.content.FileProvider; import androidx.webkit.WebViewAssetLoader;
import java.io.*; import java.net.HttpURLConnection; import java.net.URL; import java.util.ArrayList; import org.json.JSONArray;
public class MainActivity extends Activity {
  static final String BASE = "https://alexmyatwo-bot.github.io/Perfume1/";
  static final String OFFLINE = "https://appassets.androidplatform.net/www/index.html";
  WebView w;
  class Bridge {
    @JavascriptInterface public void share(final String text, final String filesJson, final String number) {
      new Thread(new Runnable() { public void run() { prepareShare(text, filesJson, number); } }).start();
    }
  }
  void copy(InputStream in, File out) throws IOException {
    FileOutputStream os = new FileOutputStream(out);
    byte[] buf = new byte[8192]; int n; while ((n = in.read(buf)) > 0) os.write(buf, 0, n);
    os.close(); in.close();
  }
  void prepareShare(final String text, String filesJson, final String number) {
    try {
      JSONArray a = new JSONArray(filesJson);
      File dir = new File(getCacheDir(), "share"); dir.mkdirs();
      File[] old = dir.listFiles(); if (old != null) for (File f : old) f.delete();
      final ArrayList<Uri> uris = new ArrayList<Uri>();
      for (int i = 0; i < a.length(); i++) {
        String rel = a.getString(i);
        File out = new File(dir, "p" + i + "_" + new File(rel).getName());
        boolean ok = false;
        try { copy(getAssets().open("www/" + rel), out); ok = true; } catch (IOException e) {}
        if (!ok) {
          HttpURLConnection c = (HttpURLConnection) new URL(BASE + rel).openConnection();
          c.setConnectTimeout(8000); c.setReadTimeout(15000);
          copy(c.getInputStream(), out);
        }
        uris.add(FileProvider.getUriForFile(this, "com.perfume.shop.files", out));
      }
      runOnUiThread(new Runnable() { public void run() { launch(text, uris, number); } });
    } catch (Exception e) {
      runOnUiThread(new Runnable() { public void run() { fallback(text, number); } });
    }
  }
  void fallback(String text, String number) {
    try { startActivity(new Intent(Intent.ACTION_VIEW, Uri.parse("https://wa.me/" + number + "?text=" + Uri.encode(text)))); } catch (Exception e2) {}
  }
  void launch(String text, ArrayList<Uri> uris, String number) {
    if (uris.isEmpty()) { fallback(text, number); return; }
    Intent it = new Intent(uris.size() == 1 ? Intent.ACTION_SEND : Intent.ACTION_SEND_MULTIPLE);
    it.setType("image/jpeg");
    if (uris.size() == 1) it.putExtra(Intent.EXTRA_STREAM, uris.get(0)); else it.putParcelableArrayListExtra(Intent.EXTRA_STREAM, uris);
    it.putExtra(Intent.EXTRA_TEXT, text);
    it.putExtra("jid", number + "@s.whatsapp.net");
    it.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION);
    String[] pk = {"com.whatsapp", "com.whatsapp.w4b"};
    for (String p : pk) {
      try { it.setPackage(p); startActivity(it); return; } catch (Exception e) {}
    }
    it.setPackage(null);
    try { startActivity(Intent.createChooser(it, "إرسال عبر")); } catch (Exception e) { fallback(text, number); }
  }
  @Override protected void onCreate(Bundle b) {
    super.onCreate(b);
    getWindow().setStatusBarColor(0xFF2A2118);
    w = new WebView(this); setContentView(w);
    WebSettings s = w.getSettings(); s.setJavaScriptEnabled(true); s.setDomStorageEnabled(true);
    w.addJavascriptInterface(new Bridge(), "AndroidShare");
    final WebViewAssetLoader l = new WebViewAssetLoader.Builder()
      .addPathHandler("/", new WebViewAssetLoader.AssetsPathHandler(this)).build();
    w.setWebViewClient(new WebViewClient() {
      @Override public WebResourceResponse shouldInterceptRequest(WebView v, WebResourceRequest r) { return l.shouldInterceptRequest(r.getUrl()); }
      @Override public boolean shouldOverrideUrlLoading(WebView v, WebResourceRequest r) {
        String h = r.getUrl().getHost();
        if ("appassets.androidplatform.net".equals(h) || "alexmyatwo-bot.github.io".equals(h)) return false;
        try { startActivity(new Intent(Intent.ACTION_VIEW, r.getUrl())); } catch (Exception e) {}
        return true;
      }
      @Override public void onReceivedError(WebView v, WebResourceRequest r, WebResourceError e) {
        if (r.isForMainFrame() && r.getUrl().toString().startsWith(BASE)) v.loadUrl(OFFLINE);
      }
    });
    w.loadUrl(BASE);
  }
  @Override public void onBackPressed() { if (w.canGoBack()) w.goBack(); else super.onBackPressed(); }
}
EOF_X
