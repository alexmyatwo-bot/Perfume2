
#!/bin/bash
set -e

D=android
W=$D/app/src/main/assets/www

mkdir -p "$D/app/src/main/java/com/perfume/shop" "$W" \
"$D/app/src/main/res/mipmap-xxxhdpi" "$D/app/src/main/res/xml"

# Copy website files
cp index.html products.json "$W/"

# Copy product images
while IFS= read -r f; do
    mkdir -p "$W/$(dirname "$f")"
    cp "$f" "$W/$f" 2>/dev/null || true
done < <(grep -o '"image": *"[^"]*"' products.json | sed 's/.*: *"//;s/"$//')

cp icon-192.png "$D/app/src/main/res/mipmap-xxxhdpi/ic_launcher.png"

cat > "$D/settings.gradle" <<'EOF'
pluginManagement {
    repositories {
        google()
        mavenCentral()
        gradlePluginPortal()
    }
}
dependencyResolutionManagement {
    repositories {
        google()
        mavenCentral()
    }
}
rootProject.name = "PerfumeShop"
include ':app'
EOF

cat > "$D/build.gradle" <<'EOF'
plugins {
    id 'com.android.application' version '8.5.2' apply false
}
EOF

cat > "$D/gradle.properties" <<'EOF'
android.useAndroidX=true
EOF

cat > "$D/app/build.gradle" <<'EOF'
plugins {
    id 'com.android.application'
}

android {
    namespace 'com.perfume.shop'
    compileSdk 34

    defaultConfig {
        applicationId 'com.perfume.shop'
        minSdk 21
        targetSdk 34
        versionCode 2
        versionName '1.1'
    }

    compileOptions {
        sourceCompatibility JavaVersion.VERSION_17
        targetCompatibility JavaVersion.VERSION_17
    }
}

dependencies {
    implementation 'androidx.webkit:webkit:1.11.0'
}
EOF

cat > "$D/app/src/main/AndroidManifest.xml" <<'EOF'
<manifest xmlns:android="http://schemas.android.com/apk/res/android">

    <uses-permission android:name="android.permission.INTERNET"/>

    <queries>
        <package android:name="com.whatsapp"/>
        <package android:name="com.whatsapp.w4b"/>
    </queries>

    <application
        android:label="عطوري"
        android:icon="@mipmap/ic_launcher"
        android:theme="@android:style/Theme.DeviceDefault.NoActionBar">

        <activity
            android:name=".MainActivity"
            android:exported="true"
            android:configChanges="orientation|screenSize|keyboardHidden">

            <intent-filter>
                <action android:name="android.intent.action.MAIN"/>
                <category android:name="android.intent.category.LAUNCHER"/>
            </intent-filter>

        </activity>

        <provider
            android:name="androidx.core.content.FileProvider"
            android:authorities="com.perfume.shop.files"
            android:exported="false"
            android:grantUriPermissions="true">

            <meta-data
                android:name="android.support.FILE_PROVIDER_PATHS"
                android:resource="@xml/file_paths"/>

        </provider>
    </application>
</manifest>
EOF

cat > "$D/app/src/main/res/xml/file_paths.xml" <<'EOF'
<paths>
    <cache-path name="share" path="share/"/>
</paths>
EOF

cat > "$D/app/src/main/java/com/perfume/shop/MainActivity.java" <<'EOF'
package com.perfume.shop;

import android.app.Activity;
import android.content.Intent;
import android.net.Uri;
import android.os.Bundle;
import android.webkit.*;
import androidx.core.content.FileProvider;
import androidx.webkit.WebViewAssetLoader;
import java.io.*;
import java.net.HttpURLConnection;
import java.net.URL;
import java.util.ArrayList;
import org.json.JSONArray;

public class MainActivity extends Activity {

    static final String BASE =
        "https://alexmyatwo-bot.github.io/Perfume2/";

    static final String OFFLINE =
        "https://appassets.androidplatform.net/www/index.html";

    WebView w;

    class Bridge {
        @JavascriptInterface
        public void share(final String text, final String filesJson,
                          final String number) {
            new Thread(() ->
                prepareShare(text, filesJson, number)
            ).start();
        }
    }

    void copy(InputStream in, File out) throws IOException {
        try (FileOutputStream os = new FileOutputStream(out)) {
            byte[] buf = new byte[8192];
            int n;
            while ((n = in.read(buf)) > 0) {
                os.write(buf, 0, n);
            }
        } finally {
            in.close();
        }
    }

    void prepareShare(final String text, String filesJson,
                      final String number) {
        try {
            JSONArray a = new JSONArray(filesJson);

            File dir = new File(getCacheDir(), "share");
            dir.mkdirs();

            File[] old = dir.listFiles();
            if (old != null) {
                for (File f : old) f.delete();
            }

            ArrayList<Uri> uris = new ArrayList<>();

            for (int i = 0; i < a.length(); i++) {
                String rel = a.getString(i);

                File out = new File(dir,
                    "p" + i + "_" + new File(rel).getName());

                boolean ok = false;

                try {
                    copy(getAssets().open("www/" + rel), out);
                    ok = true;
                } catch (IOException ignored) {}

                if (!ok) {
                    HttpURLConnection c =
                        (HttpURLConnection)
                        new URL(BASE + rel).openConnection();

                    c.setConnectTimeout(8000);
                    c.setReadTimeout(15000);
                    copy(c.getInputStream(), out);
                    c.disconnect();
                }

                uris.add(FileProvider.getUriForFile(
                    this, "com.perfume.shop.files", out));
            }

            Intent send = new Intent(Intent.ACTION_SEND_MULTIPLE);
            send.setType("image/*");
            send.putExtra(Intent.EXTRA_TEXT, text);
            send.putParcelableArrayListExtra(
                Intent.EXTRA_STREAM, uris);

            send.addFlags(
                Intent.FLAG_GRANT_READ_URI_PERMISSION);

            startActivity(
                Intent.createChooser(send, "عطوري"));

        } catch (Exception e) {
            e.printStackTrace();
        }
    }

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);

        w = new WebView(this);

        w.getSettings().setJavaScriptEnabled(true);
        w.getSettings().setDomStorageEnabled(true);

        WebViewAssetLoader loader =
            new WebViewAssetLoader.Builder()
                .addPathHandler(
                    "/www/",
                    new WebViewAssetLoader.AssetsPathHandler(
                        this, "www"
                    )
                )
                .build();

        w.setWebViewClient(new WebViewClient() {

            @Override
            public WebResourceResponse shouldInterceptRequest(
                WebView view,
                WebResourceRequest request) {

                return loader.shouldInterceptRequest(
                    request.getUrl());
            }
        });

        w.addJavascriptInterface(new Bridge(), "Android");

        setContentView(w);
        w.loadUrl(OFFLINE);
    }
}
EOF
