#!/usr/bin/env bash
set -euo pipefail

# The release signing key is supplied by GitHub Actions Secrets and must never
# be committed. Set KEYSTORE_BASE64, KEYSTORE_PASSWORD, KEY_ALIAS and
# KEY_PASSWORD in the repository's Actions secrets.
if [ -z "${KEYSTORE_BASE64:-}" ]; then
  echo "Missing KEYSTORE_BASE64. Add it in GitHub Settings > Secrets and variables > Actions." >&2
  exit 1
fi
if [ -z "${KEYSTORE_PASSWORD:-}" ] || [ -z "${KEY_PASSWORD:-}" ]; then
  echo "Missing KEYSTORE_PASSWORD or KEY_PASSWORD (GitHub Actions secrets)." >&2
  exit 1
fi
printf '%s' "$KEYSTORE_BASE64" | base64 -d > jlsjy.p12
if [ ! -s jlsjy.p12 ]; then
  echo "Failed to decode KEYSTORE_BASE64." >&2
  exit 1
fi
chmod 600 jlsjy.p12 2>/dev/null || true
cleanup_signing_key() { rm -f jlsjy.p12; }
trap cleanup_signing_key EXIT

# Generate the Android project files.
HTML_FILE=""
for f in 千题渡.html app.html; do
  if [ -f "$f" ]; then HTML_FILE="$f"; break; fi
done
if [ -z "$HTML_FILE" ]; then
  HTML_FILE="$(find . -maxdepth 1 -type f -name '*.html' | head -n 1)"
fi
if [ -z "$HTML_FILE" ]; then
  echo "Missing HTML file. Put 千题渡.html in the repository root."
  exit 1
fi
ICON_FILE=""
for f in icon.jpg icon.jpeg icon.png; do
  if [ -f "$f" ]; then ICON_FILE="$f"; break; fi
done
if [ -z "$ICON_FILE" ]; then
  ICON_FILE="$(find . -maxdepth 1 -type f \( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' \) ! -iname 'splash*' ! -iname 'brand-splash*' ! -iname 'guide-api*' | head -n 1)"
fi
if [ -z "$ICON_FILE" ]; then
  echo "Missing icon image. Put icon.jpg (or icon.png) in the repository root."
  exit 1
fi
SPLASH_LIGHT_FILE=""
for f in splash-light.jpg splash-light.jpeg splash-light.png splash.jpg splash.jpeg splash.png brand-splash.jpg brand-splash.jpeg brand-splash.png; do
  if [ -f "$f" ]; then SPLASH_LIGHT_FILE="$f"; break; fi
done
SPLASH_DARK_FILE=""
for f in splash-dark.jpg splash-dark.jpeg splash-dark.png; do
  if [ -f "$f" ]; then SPLASH_DARK_FILE="$f"; break; fi
done
SPLASH_PHONE_LIGHT_FILE=""
for f in splash-phone-light.jpg splash-phone-light.jpeg splash-phone-light.png splash-light-phone.jpg splash-light-phone.jpeg splash-light-phone.png; do
  if [ -f "$f" ]; then SPLASH_PHONE_LIGHT_FILE="$f"; break; fi
done
SPLASH_PHONE_DARK_FILE=""
for f in splash-phone-dark.jpg splash-phone-dark.jpeg splash-phone-dark.png splash-dark-phone.jpg splash-dark-phone.jpeg splash-dark-phone.png; do
  if [ -f "$f" ]; then SPLASH_PHONE_DARK_FILE="$f"; break; fi
done
if [ -z "$SPLASH_LIGHT_FILE" ]; then
  echo "No light splash image found. Put splash-light.jpg in the repository root; using the icon as fallback."
  SPLASH_LIGHT_FILE="$ICON_FILE"
fi
if [ -z "$SPLASH_DARK_FILE" ]; then SPLASH_DARK_FILE="$SPLASH_LIGHT_FILE"; fi
if [ -z "$SPLASH_PHONE_LIGHT_FILE" ]; then SPLASH_PHONE_LIGHT_FILE="$SPLASH_LIGHT_FILE"; fi
if [ -z "$SPLASH_PHONE_DARK_FILE" ]; then SPLASH_PHONE_DARK_FILE="$SPLASH_DARK_FILE"; fi

mkdir -p app/src/main/java/com/jlsjy/app
mkdir -p app/src/main/assets
mkdir -p app/src/main/res/drawable
mkdir -p app/src/main/res/drawable-night
mkdir -p app/src/main/res/drawable-nodpi
mkdir -p app/src/main/res/values
mkdir -p app/src/main/res/values-night
mkdir -p app/src/main/res/xml
mkdir -p app/src/main/res/mipmap-mdpi
mkdir -p app/src/main/res/mipmap-hdpi
mkdir -p app/src/main/res/mipmap-xhdpi
mkdir -p app/src/main/res/mipmap-xxhdpi
mkdir -p app/src/main/res/mipmap-xxxhdpi
cp "$HTML_FILE" app/src/main/assets/index.html
if [ -f guide-api.jpg ]; then cp guide-api.jpg app/src/main/assets/guide-api.jpg; fi
rm -f app/src/main/res/drawable/splash.jpg app/src/main/res/drawable-night/splash.jpg
convert "$SPLASH_LIGHT_FILE" -auto-orient -resize '2880x2880>' -quality 90 app/src/main/res/drawable-nodpi/splash_tablet.jpg
convert "$SPLASH_DARK_FILE" -auto-orient -resize '2880x2880>' -quality 90 app/src/main/res/drawable-nodpi/splash_tablet_dark.jpg
convert "$SPLASH_PHONE_LIGHT_FILE" -auto-orient -resize '2880x2880>' -quality 90 app/src/main/res/drawable-nodpi/splash_phone.jpg
convert "$SPLASH_PHONE_DARK_FILE" -auto-orient -resize '2880x2880>' -quality 90 app/src/main/res/drawable-nodpi/splash_phone_dark.jpg

convert "$ICON_FILE" -resize 48x48 app/src/main/res/mipmap-mdpi/ic_launcher.png
convert "$ICON_FILE" -resize 72x72 app/src/main/res/mipmap-hdpi/ic_launcher.png
convert "$ICON_FILE" -resize 96x96 app/src/main/res/mipmap-xhdpi/ic_launcher.png
convert "$ICON_FILE" -resize 144x144 app/src/main/res/mipmap-xxhdpi/ic_launcher.png
convert "$ICON_FILE" -resize 192x192 app/src/main/res/mipmap-xxxhdpi/ic_launcher.png

cat > settings.gradle <<'EOF'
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
rootProject.name = "千题渡"
include ':app'
EOF

cat > build.gradle <<'EOF'
plugins {
    id 'com.android.application' version '8.5.2' apply false
}
EOF

cat > gradle.properties <<'EOF'
org.gradle.jvmargs=-Xmx2048m -Dfile.encoding=UTF-8
android.useAndroidX=true
EOF

cat > app/build.gradle <<'EOF'
plugins {
    id 'com.android.application'
}

def buildNumber = (System.getenv("GITHUB_RUN_NUMBER") ?: "1").toInteger()
def updateRepo = System.getenv("GITHUB_REPOSITORY") ?: ""

android {
    namespace 'com.jlsjy.app'
    compileSdk 34

    defaultConfig {
        applicationId "com.jlsjy.app"
        minSdk 26
        targetSdk 34
        versionCode buildNumber
        versionName "1.0." + buildNumber
        buildConfigField "String", "UPDATE_REPO", "\"${updateRepo}\""
    }

    signingConfigs {
        release {
            storeFile rootProject.file("jlsjy.p12")
            storeType "PKCS12"
            storePassword System.getenv("KEYSTORE_PASSWORD")
            keyAlias (System.getenv("KEY_ALIAS") ?: "qiantidu")
            keyPassword System.getenv("KEY_PASSWORD")
        }
    }

    buildTypes {
        release {
            signingConfig signingConfigs.release
            minifyEnabled false
        }
    }

    lint {
        checkReleaseBuilds false
        abortOnError false
    }

    compileOptions {
        sourceCompatibility JavaVersion.VERSION_17
        targetCompatibility JavaVersion.VERSION_17
    }

    buildFeatures {
        buildConfig true
    }
}

dependencies {
    implementation 'androidx.core:core:1.13.1'
    implementation 'com.squareup.okhttp3:okhttp:4.12.0'
    implementation 'com.google.android.gms:play-services-tasks:18.2.0'
    implementation 'com.google.mlkit:text-recognition:16.0.1'
    implementation 'com.google.mlkit:text-recognition-chinese:16.0.1'
}
EOF

cat > app/src/main/res/values/styles.xml <<'EOF'
<?xml version="1.0" encoding="utf-8"?>
<resources>
    <color name="splash_bg">#EEF7FF</color>
    <style name="AppTheme" parent="@android:style/Theme.Material.Light.NoActionBar">
        <item name="android:windowBackground">@color/splash_bg</item>
        <item name="android:statusBarColor">@android:color/transparent</item>
        <item name="android:navigationBarColor">@android:color/transparent</item>
        <item name="android:windowLightStatusBar">true</item>
        <item name="android:windowDrawsSystemBarBackgrounds">true</item>
    </style>
</resources>
EOF
cat > app/src/main/res/values-night/styles.xml <<'EOF'
<?xml version="1.0" encoding="utf-8"?>
<resources>
    <color name="splash_bg">#0A1A34</color>
    <style name="AppTheme" parent="@android:style/Theme.Material.NoActionBar">
        <item name="android:windowBackground">@color/splash_bg</item>
        <item name="android:statusBarColor">@android:color/transparent</item>
        <item name="android:navigationBarColor">@android:color/transparent</item>
        <item name="android:windowLightStatusBar">false</item>
        <item name="android:windowDrawsSystemBarBackgrounds">true</item>
    </style>
</resources>
EOF

cat > app/src/main/AndroidManifest.xml <<'EOF'
<?xml version="1.0" encoding="utf-8"?>
<manifest xmlns:android="http://schemas.android.com/apk/res/android">
    <uses-permission android:name="android.permission.INTERNET" />
    <uses-permission android:name="android.permission.REQUEST_INSTALL_PACKAGES" />
    <application
        android:label="千题渡"
        android:icon="@mipmap/ic_launcher"
        android:allowBackup="true"
        android:hardwareAccelerated="true"
        android:usesCleartextTraffic="true"
        android:theme="@style/AppTheme">
        <activity
            android:name=".MainActivity"
            android:exported="true"
            android:configChanges="orientation|screenSize|keyboardHidden|screenLayout|smallestScreenSize|uiMode"
            android:windowSoftInputMode="adjustResize">
            <intent-filter>
                <action android:name="android.intent.action.MAIN" />
                <category android:name="android.intent.category.LAUNCHER" />
            </intent-filter>
        </activity>
        <provider
            android:name="androidx.core.content.FileProvider"
            android:authorities="${applicationId}.fileprovider"
            android:exported="false"
            android:grantUriPermissions="true">
            <meta-data
                android:name="android.support.FILE_PROVIDER_PATHS"
                android:resource="@xml/file_paths" />
        </provider>
    </application>
</manifest>
EOF

cat > app/src/main/res/xml/file_paths.xml <<'EOF'
<?xml version="1.0" encoding="utf-8"?>
<paths xmlns:android="http://schemas.android.com/apk/res/android">
    <cache-path name="updates" path="updates/" />
</paths>
EOF

cat > app/src/main/java/com/jlsjy/app/MainActivity.java <<'EOF'
package com.jlsjy.app;

import android.app.Activity;
import android.app.AlertDialog;
import android.app.ProgressDialog;
import android.content.ClipData;
import android.content.Intent;
import android.content.SharedPreferences;
import android.content.ComponentCallbacks2;
import android.content.res.Configuration;
import android.graphics.Bitmap;
import android.graphics.BitmapFactory;
import android.graphics.Canvas;
import android.graphics.Color;
import android.graphics.drawable.ColorDrawable;
import android.graphics.pdf.PdfRenderer;
import android.hardware.display.DisplayManager;
import android.net.Uri;
import android.os.Build;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.os.ParcelFileDescriptor;
import android.os.SystemClock;
import android.provider.Settings;
import android.view.Display;
import android.view.HapticFeedbackConstants;
import android.view.View;
import android.view.ViewGroup;
import android.view.WindowInsets;
import android.view.WindowManager;
import android.webkit.JavascriptInterface;
import android.webkit.JsResult;
import android.webkit.ValueCallback;
import android.webkit.WebChromeClient;
import android.webkit.WebSettings;
import android.webkit.WebView;
import android.webkit.WebViewClient;
import android.widget.FrameLayout;
import android.widget.ImageView;
import android.widget.Toast;
import androidx.core.content.FileProvider;
import com.google.android.gms.tasks.Tasks;
import com.google.mlkit.vision.common.InputImage;
import com.google.mlkit.vision.text.Text;
import com.google.mlkit.vision.text.TextRecognition;
import com.google.mlkit.vision.text.TextRecognizer;
import com.google.mlkit.vision.text.chinese.ChineseTextRecognizerOptions;
import java.net.InetAddress;
import java.net.UnknownHostException;
import java.util.ArrayList;
import java.util.List;
import java.util.concurrent.TimeUnit;
import java.io.BufferedReader;
import java.io.File;
import java.io.FileOutputStream;
import java.io.InputStream;
import java.io.InputStreamReader;
import java.io.OutputStream;
import java.net.HttpURLConnection;
import java.net.URL;
import java.nio.charset.StandardCharsets;
import okhttp3.Dns;
import okhttp3.HttpUrl;
import okhttp3.MediaType;
import okhttp3.OkHttpClient;
import okhttp3.Request;
import okhttp3.RequestBody;
import okhttp3.Response;
import okhttp3.ResponseBody;
import org.json.JSONArray;
import org.json.JSONObject;

public class MainActivity extends Activity {
    private WebView webView;
    private ImageView splashView;
    private FrameLayout root;
    private boolean pageLoaded = false;
    private boolean splashHidden = false;
    private boolean splashDelayPending = false;
    private long splashStartAt = 0;
    private static final long MIN_SPLASH_MS = 1800;
    private int safeTopPx = 0;
    private int safeBottomPx = 0;
    private ValueCallback<Uri[]> filePathCallback;
    private Uri lastPickedUri;
    private String pendingName;
    private String pendingText;
    private DisplayManager displayManager;
    private DisplayManager.DisplayListener displayListener;
    private volatile String refreshInfoJson = "";
    private float lastRequestedRefreshRate = 0f;
    private AlertDialog updateDialog;
    private AlertDialog updateInfoDialog;
    private ProgressDialog updateProgressDialog;
    private boolean updateChecking = false;
    private boolean manualCheckPending = false;
    private boolean updateDownloading = false;
    private File pendingInstallApk;
    private static final int REQUEST_FILE = 1001;
    private static final int REQUEST_SAVE = 1002;
    private static final MediaType JSON_MEDIA = MediaType.parse("application/json; charset=utf-8");
    private static final OkHttpClient DOH_CLIENT = new OkHttpClient.Builder()
            .connectTimeout(6, TimeUnit.SECONDS)
            .readTimeout(6, TimeUnit.SECONDS)
            .writeTimeout(6, TimeUnit.SECONDS)
            .build();
    private static final Dns AI_DNS = new Dns() {
        @Override
        public List<InetAddress> lookup(String hostname) throws UnknownHostException {
            try {
                List<InetAddress> system = Dns.SYSTEM.lookup(hostname);
                if (system != null && !system.isEmpty()) return system;
            } catch (Exception ignored) { }
            Exception last = null;
            for (String dohHost : new String[]{"223.5.5.5", "223.6.6.6"}) {
                try {
                    List<InetAddress> addrs = dohLookup(hostname, dohHost);
                    if (addrs != null && !addrs.isEmpty()) return addrs;
                } catch (Exception e) {
                    last = e;
                }
            }
            String detail = last != null && last.getMessage() != null ? "：" + last.getMessage() : "";
            UnknownHostException uhe = new UnknownHostException("无法解析 " + hostname + "（系统 DNS 与 DoH 兜底均失败" + detail + "）");
            if (last != null) uhe.initCause(last);
            throw uhe;
        }
    };
    private static final OkHttpClient AI_CLIENT = new OkHttpClient.Builder()
            .dns(AI_DNS)
            .connectTimeout(30, TimeUnit.SECONDS)
            .readTimeout(180, TimeUnit.SECONDS)
            .writeTimeout(30, TimeUnit.SECONDS)
            .build();
    private static final OkHttpClient UPDATE_CLIENT = new OkHttpClient.Builder()
            .dns(AI_DNS)
            .connectTimeout(20, TimeUnit.SECONDS)
            .readTimeout(90, TimeUnit.SECONDS)
            .writeTimeout(20, TimeUnit.SECONDS)
            .build();

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        splashStartAt = SystemClock.elapsedRealtime();
        setupEdgeToEdge();
        boolean systemDark = isSystemDark();
        int splashBg = getResources().getColor(R.color.splash_bg, getTheme());
        getWindow().setBackgroundDrawable(new ColorDrawable(splashBg));
        root = new FrameLayout(this);
        root.setBackgroundColor(splashBg);
        webView = new WebView(this);
        webView.setBackgroundColor(splashBg);
        webView.setVerticalScrollBarEnabled(false);
        webView.setHorizontalScrollBarEnabled(false);
        webView.setOverScrollMode(View.OVER_SCROLL_NEVER);
        root.addView(webView, new FrameLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT));
        splashView = new ImageView(this);
        splashView.setImageResource(splashRes(systemDark));
        splashView.setScaleType(isTabletScreen() ? ImageView.ScaleType.FIT_CENTER : ImageView.ScaleType.CENTER_CROP);
        splashView.setBackgroundColor(splashBg);
        root.addView(splashView, new FrameLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT));
        applyChrome(splashBg, systemDark);
        root.setOnApplyWindowInsetsListener(new View.OnApplyWindowInsetsListener() {
            @Override
            public WindowInsets onApplyWindowInsets(View v, WindowInsets insets) {
                safeTopPx = insets.getSystemWindowInsetTop();
                safeBottomPx = insets.getSystemWindowInsetBottom();
                dispatchSafeArea();
                return insets;
            }
        });
        setContentView(root);
        applyMaxRefreshRate();
        registerDisplayListener();

        WebSettings settings = webView.getSettings();
        settings.setJavaScriptEnabled(true);
        settings.setDomStorageEnabled(true);
        settings.setDatabaseEnabled(false);
        settings.setAllowFileAccess(true);
        settings.setAllowContentAccess(true);
        settings.setCacheMode(WebSettings.LOAD_NO_CACHE);
        settings.setSaveFormData(false);
        settings.setGeolocationEnabled(false);
        settings.setJavaScriptCanOpenWindowsAutomatically(false);
        settings.setMediaPlaybackRequiresUserGesture(true);
        settings.setTextZoom(100);
        settings.setSupportZoom(false);
        settings.setBuiltInZoomControls(false);
        WebView.setWebContentsDebuggingEnabled(false);

        webView.addJavascriptInterface(new Bridge(), "AndroidApp");
        webView.setWebViewClient(new WebViewClient() {
            @Override
            public void onPageFinished(WebView view, String url) {
                pageLoaded = true;
                maybeHideSplash();
                dispatchSafeArea();
            }
        });

        webView.setWebChromeClient(new WebChromeClient() {
            @Override
            public boolean onShowFileChooser(WebView view, ValueCallback<Uri[]> callback, WebChromeClient.FileChooserParams params) {
                if (filePathCallback != null) {
                    filePathCallback.onReceiveValue(null);
                }
                filePathCallback = callback;
                try {
                    startActivityForResult(params.createIntent(), REQUEST_FILE);
                } catch (Exception e) {
                    filePathCallback = null;
                    callback.onReceiveValue(null);
                }
                return true;
            }

            @Override
            public boolean onJsAlert(WebView view, String url, String message, JsResult result) {
                new AlertDialog.Builder(MainActivity.this)
                        .setMessage(message)
                        .setPositiveButton("确定", null)
                        .show();
                result.cancel();
                return true;
            }
        });

        webView.loadUrl("file:///android_asset/index.html");
    }

    @Override
    protected void onActivityResult(int requestCode, int resultCode, Intent data) {
        super.onActivityResult(requestCode, resultCode, data);
        if (requestCode == REQUEST_FILE && filePathCallback != null) {
            ValueCallback<Uri[]> callback = filePathCallback;
            filePathCallback = null;
            Uri[] results = WebChromeClient.FileChooserParams.parseResult(resultCode, data);
            lastPickedUri = (results != null && results.length > 0) ? results[0] : null;
            callback.onReceiveValue(results);
            return;
        }
        if (requestCode == REQUEST_SAVE) {
            if (resultCode == RESULT_OK && data != null && data.getData() != null && pendingText != null) {
                OutputStream os = null;
                try {
                    os = getContentResolver().openOutputStream(data.getData());
                    if (os != null) {
                        os.write(pendingText.getBytes(StandardCharsets.UTF_8));
                        Toast.makeText(this, "已保存", Toast.LENGTH_SHORT).show();
                    }
                } catch (Exception e) {
                    Toast.makeText(this, "保存失败：" + e.getMessage(), Toast.LENGTH_LONG).show();
                } finally {
                    if (os != null) {
                        try { os.close(); } catch (Exception ignored) {}
                    }
                }
            }
            pendingName = null;
            pendingText = null;
        }
    }

    @Override
    public void onBackPressed() {
        if (webView != null && webView.canGoBack()) {
            webView.goBack();
        } else {
            super.onBackPressed();
        }
    }

    @Override
    protected void onPause() {
        if (webView != null) { try { webView.onPause(); } catch (Exception ignored) {} }
        super.onPause();
    }

    @Override
    protected void onResume() {
        super.onResume();
        applyMaxRefreshRate();
        if (webView != null) { try { webView.onResume(); } catch (Exception ignored) {} }
        if (webView != null) {
            try { webView.evaluateJavascript("window.__resumeUpdateCheck && window.__resumeUpdateCheck()", null); }
            catch (Exception ignored) {}
        }
        if (pendingInstallApk != null) {
            try {
                if (getPackageManager().canRequestPackageInstalls()) {
                    File f = pendingInstallApk;
                    pendingInstallApk = null;
                    installApk(f);
                }
            } catch (Exception ignored) {}
        }
    }

    @Override
    public void onConfigurationChanged(Configuration newConfig) {
        super.onConfigurationChanged(newConfig);
        applyMaxRefreshRate();
    }

    @Override
    public void onLowMemory() {
        super.onLowMemory();
        trimWebViewMemory();
    }

    @Override
    public void onTrimMemory(int level) {
        super.onTrimMemory(level);
        if (webView == null) return;
        if (level >= ComponentCallbacks2.TRIM_MEMORY_UI_HIDDEN) {
            try { webView.clearCache(true); } catch (Exception ignored) {}
        }
        if (level >= ComponentCallbacks2.TRIM_MEMORY_UI_HIDDEN) trimWebViewMemory();
    }

    private void trimWebViewMemory() {
        if (webView == null) return;
        try { webView.clearCache(false); } catch (Exception ignored) {}
        try { webView.evaluateJavascript("window.__trimMemory && window.__trimMemory()", null); } catch (Exception ignored) {}
    }

    private String updateBaseUrl() {
        String repo = BuildConfig.UPDATE_REPO == null ? "" : BuildConfig.UPDATE_REPO.trim();
        if (repo.isEmpty()) return "";
        return "https://github.com/" + repo + "/releases/latest/download/";
    }

    private void checkForUpdate(final boolean manual) {
        if (updateDownloading) {
            if (manual) Toast.makeText(this, "正在下载更新，请稍候", Toast.LENGTH_SHORT).show();
            return;
        }
        if (updateChecking) {
            if (manual) {
                manualCheckPending = true;
                Toast.makeText(this, "正在检查更新，请稍候", Toast.LENGTH_SHORT).show();
            }
            return;
        }
        final String base = updateBaseUrl();
        if (base.isEmpty()) {
            if (manual) showUpdateInfoDialog("检查更新", "当前安装包不是从 GitHub Actions 构建，暂时不能自动更新。");
            return;
        }
        if (manual) Toast.makeText(this, "正在检查更新…", Toast.LENGTH_SHORT).show();
        updateChecking = true;
        new Thread(new Runnable() {
            @Override
            public void run() {
                String error = "";
                JSONObject info = null;
                try {
                    Request req = new Request.Builder()
                            .url(base + "version.json")
                            .header("User-Agent", "Qiantidu/" + BuildConfig.VERSION_NAME)
                            .header("Cache-Control", "no-cache")
                            .build();
                    try (Response resp = UPDATE_CLIENT.newCall(req).execute()) {
                        if (!resp.isSuccessful() || resp.body() == null) throw new Exception("HTTP " + resp.code());
                        info = new JSONObject(resp.body().string());
                    }
                } catch (Exception e) {
                    error = e.getMessage() == null ? "网络请求失败" : e.getMessage();
                }
                final JSONObject result = info;
                final String err = error;
                runOnUiThread(new Runnable() {
                    @Override
                    public void run() {
                        updateChecking = false;
                        final boolean report = manual || manualCheckPending;
                        manualCheckPending = false;
                        if (isFinishing() || isDestroyed()) return;
                        if (!err.isEmpty() || result == null) {
                            if (report) showUpdateInfoDialog("检查更新失败", "无法连接更新服务器：" + (err.isEmpty() ? "网络请求失败" : err) + "\n请检查网络后重试。");
                            return;
                        }
                        int latestCode = result.optInt("versionCode", 0);
                        if (latestCode <= 0) {
                            if (report) showUpdateInfoDialog("检查更新失败", "更新服务器返回的版本信息无效，请稍后再试。");
                            return;
                        }
                        String latestName = result.optString("versionName", "").trim();
                        if (latestName.isEmpty()) latestName = "1.0." + latestCode;
                        if (latestCode <= BuildConfig.VERSION_CODE) {
                            if (report) showUpdateInfoDialog("当前已是最新版本", "当前版本：" + BuildConfig.VERSION_NAME + "\n不需要更新。");
                            return;
                        }
                        SharedPreferences prefs = getSharedPreferences("qiantidu_update", MODE_PRIVATE);
                        if (!report && prefs.getInt("skipped_version", -1) == latestCode) return;
                        showUpdateDialog(latestCode, latestName, result.optString("notes", ""));
                    }
                });
            }
        }).start();
    }

    private void showUpdateDialog(final int latestCode, final String latestName, String notes) {
        if (isFinishing() || isDestroyed()) return;
        if (updateInfoDialog != null) { try { updateInfoDialog.dismiss(); } catch (Exception ignored) {} updateInfoDialog = null; }
        if (updateDialog != null) {
            try { updateDialog.dismiss(); } catch (Exception ignored) {}
            updateDialog = null;
        }
        String n = notes == null ? "" : notes.trim();
        if (n.length() > 1600) n = n.substring(0, 1600) + "…";
        StringBuilder msg = new StringBuilder();
        msg.append("当前版本：").append(BuildConfig.VERSION_NAME).append("\n");
        msg.append("最新版本：").append(latestName).append("\n\n");
        if (!n.isEmpty()) msg.append(n).append("\n\n");
        msg.append("下载后由系统确认安装，题库、做题记录和 API Key 不会丢失。");
        updateDialog = new AlertDialog.Builder(this)
                .setTitle("发现新版本")
                .setMessage(msg.toString())
                .setPositiveButton("更新", (dialog, which) -> downloadUpdate())
                .setNegativeButton("暂不更新", (dialog, which) ->
                        getSharedPreferences("qiantidu_update", MODE_PRIVATE).edit()
                                .putInt("skipped_version", latestCode).apply())
                .create();
        updateDialog.show();
    }

    private void showUpdateInfoDialog(String title, String message) {
        if (isFinishing() || isDestroyed()) return;
        if (updateInfoDialog != null) { try { updateInfoDialog.dismiss(); } catch (Exception ignored) {} updateInfoDialog = null; }
        final AlertDialog dialog = new AlertDialog.Builder(this)
                .setTitle(title)
                .setMessage(message)
                .setPositiveButton("知道了", null)
                .create();
        dialog.setOnDismissListener(d -> {
            if (updateInfoDialog == dialog) updateInfoDialog = null;
        });
        updateInfoDialog = dialog;
        dialog.show();
    }

    private void downloadUpdate() {
        if (updateDownloading) return;
        final String base = updateBaseUrl();
        if (base.isEmpty()) {
            Toast.makeText(this, "没有配置更新地址", Toast.LENGTH_LONG).show();
            return;
        }
        File dir = new File(getCacheDir(), "updates");
        if (!dir.exists() && !dir.mkdirs()) {
            Toast.makeText(this, "无法创建下载目录", Toast.LENGTH_LONG).show();
            return;
        }
        final File apk = new File(dir, "qiantidu.apk");
        if (apk.exists()) apk.delete();
        final ProgressDialog pd = new ProgressDialog(this);
        pd.setTitle("正在下载更新");
        pd.setMessage("连接中…");
        pd.setProgressStyle(ProgressDialog.STYLE_HORIZONTAL);
        pd.setIndeterminate(true);
        pd.setCancelable(false);
        try {
            pd.show();
        } catch (Exception e) {
            Toast.makeText(this, "无法显示下载进度", Toast.LENGTH_LONG).show();
            return;
        }
        updateProgressDialog = pd;
        updateDownloading = true;
        new Thread(new Runnable() {
            @Override
            public void run() {
                String error = "";
                try {
                    Request req = new Request.Builder()
                            .url(base + "qiantidu.apk")
                            .header("User-Agent", "Qiantidu/" + BuildConfig.VERSION_NAME)
                            .header("Cache-Control", "no-cache")
                            .build();
                    try (Response resp = UPDATE_CLIENT.newCall(req).execute()) {
                        if (!resp.isSuccessful() || resp.body() == null) throw new Exception("HTTP " + resp.code());
                        ResponseBody rb = resp.body();
                        final long total = rb.contentLength();
                        runOnUiThread(new Runnable() {
                            @Override
                            public void run() {
                                if (updateProgressDialog != null && total > 0) {
                                    updateProgressDialog.setIndeterminate(false);
                                    updateProgressDialog.setMax(100);
                                    updateProgressDialog.setProgress(0);
                                }
                            }
                        });
                        try (InputStream in = rb.byteStream(); FileOutputStream out = new FileOutputStream(apk)) {
                            byte[] buf = new byte[16384];
                            long done = 0;
                            int n;
                            int last = -1;
                            while ((n = in.read(buf)) > 0) {
                                out.write(buf, 0, n);
                                done += n;
                                if (total > 0) {
                                    int pct = (int) (done * 100 / total);
                                    if (pct != last) {
                                        last = pct;
                                        final int pp = pct;
                                        runOnUiThread(new Runnable() {
                                            @Override
                                            public void run() {
                                                if (updateProgressDialog != null) {
                                                    updateProgressDialog.setProgress(pp);
                                                    updateProgressDialog.setMessage("已下载 " + pp + "%");
                                                }
                                            }
                                        });
                                    }
                                }
                            }
                        }
                    }
                } catch (Exception e) {
                    error = e.getMessage() == null ? "下载失败" : e.getMessage();
                }
                final String err = error;
                runOnUiThread(new Runnable() {
                    @Override
                    public void run() {
                        updateDownloading = false;
                        if (updateProgressDialog != null) {
                            try { updateProgressDialog.dismiss(); } catch (Exception ignored) {}
                            updateProgressDialog = null;
                        }
                        if (isFinishing() || isDestroyed()) return;
                        if (!err.isEmpty() || !apk.exists() || apk.length() == 0) {
                            Toast.makeText(MainActivity.this, "更新下载失败：" + err, Toast.LENGTH_LONG).show();
                            return;
                        }
                        installApk(apk);
                    }
                });
            }
        }).start();
    }

    private void installApk(File apk) {
        try {
            if (!getPackageManager().canRequestPackageInstalls()) {
                pendingInstallApk = apk;
                Toast.makeText(this, "请允许千题渡安装未知应用，授权后返回会自动继续", Toast.LENGTH_LONG).show();
                Intent settings = new Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES, Uri.parse("package:" + getPackageName()));
                settings.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
                startActivity(settings);
                return;
            }
            Uri uri = FileProvider.getUriForFile(this, getPackageName() + ".fileprovider", apk);
            Intent install = new Intent(Intent.ACTION_VIEW);
            install.setDataAndType(uri, "application/vnd.android.package-archive");
            install.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION | Intent.FLAG_ACTIVITY_NEW_TASK);
            install.setClipData(ClipData.newRawUri("qiantidu.apk", uri));
            startActivity(install);
        } catch (Exception e) {
            String em = e.getMessage() == null ? "未知错误" : e.getMessage();
            Toast.makeText(this, "无法启动安装：" + em, Toast.LENGTH_LONG).show();
        }
    }

    @Override
    protected void onDestroy() {
        unregisterDisplayListener();
        if (updateDialog != null) { try { updateDialog.dismiss(); } catch (Exception ignored) {} updateDialog = null; }
        if (updateInfoDialog != null) { try { updateInfoDialog.dismiss(); } catch (Exception ignored) {} updateInfoDialog = null; }
        if (updateProgressDialog != null) { try { updateProgressDialog.dismiss(); } catch (Exception ignored) {} updateProgressDialog = null; }
        pendingInstallApk = null;
        if (webView != null) {
            final WebView wb = webView;
            try {
                if (root != null) root.removeView(wb);
            } catch (Exception ignored) {}
            try { wb.stopLoading(); } catch (Exception ignored) {}
            try { wb.loadUrl("about:blank"); } catch (Exception ignored) {}
            try { wb.clearHistory(); } catch (Exception ignored) {}
            try { wb.destroy(); } catch (Exception ignored) {}
            webView = null;
        }
        splashView = null;
        super.onDestroy();
    }

    private void maybeHideSplash() {
        if (!pageLoaded || splashHidden || splashView == null) return;
        long left = MIN_SPLASH_MS - (SystemClock.elapsedRealtime() - splashStartAt);
        if (left > 0) {
            if (!splashDelayPending) {
                splashDelayPending = true;
                root.postDelayed(new Runnable() {
                    @Override
                    public void run() {
                        splashDelayPending = false;
                        maybeHideSplash();
                    }
                }, left);
            }
            return;
        }
        splashHidden = true;
        hideSplash();
    }

    private void hideSplash() {
        final ImageView splash = splashView;
        if (splash == null) return;
        splashView = null;
        splash.animate().alpha(0f).setDuration(320).withEndAction(new Runnable() {
            @Override
            public void run() {
                ViewGroup parent = splash.getParent() instanceof ViewGroup ? (ViewGroup) splash.getParent() : null;
                if (parent != null) parent.removeView(splash);
                try { splash.setImageDrawable(null); } catch (Exception ignored) {}
            }
        }).start();
    }

    private boolean isSystemDark() {
        int mode = getResources().getConfiguration().uiMode & Configuration.UI_MODE_NIGHT_MASK;
        return mode == Configuration.UI_MODE_NIGHT_YES;
    }

    private int splashRes(boolean dark) {
        if (dark) return isTabletScreen() ? R.drawable.splash_tablet_dark : R.drawable.splash_phone_dark;
        return isTabletScreen() ? R.drawable.splash_tablet : R.drawable.splash_phone;
    }

    private boolean isTabletScreen() {
        return getResources().getConfiguration().smallestScreenWidthDp >= 600;
    }

    private void setupEdgeToEdge() {
        if (Build.VERSION.SDK_INT >= 30) {
            getWindow().setDecorFitsSystemWindows(false);
        } else {
            int flags = View.SYSTEM_UI_FLAG_LAYOUT_STABLE
                    | View.SYSTEM_UI_FLAG_LAYOUT_FULLSCREEN
                    | View.SYSTEM_UI_FLAG_LAYOUT_HIDE_NAVIGATION;
            getWindow().getDecorView().setSystemUiVisibility(flags);
        }
        getWindow().setStatusBarColor(Color.TRANSPARENT);
        getWindow().setNavigationBarColor(Color.TRANSPARENT);
        if (Build.VERSION.SDK_INT >= 29) {
            getWindow().setNavigationBarContrastEnforced(false);
        }
    }

    private Display currentDisplay() {
        try {
            if (Build.VERSION.SDK_INT >= 30) {
                Display d = getDisplay();
                if (d != null) return d;
            }
        } catch (Throwable ignored) {}
        try {
            return getWindowManager().getDefaultDisplay();
        } catch (Throwable ignored) {}
        return null;
    }

    private static float modeRefreshRate(Display.Mode mode) {
        return mode == null ? 0f : mode.getRefreshRate();
    }

    /**
     * Ask the system for the highest refresh-rate display mode that matches the
     * current resolution. WebView renders in step with the window, so this is
     * what raises the whole app (animations, scrolling and handwriting) above
     * the default 60Hz that many tablets impose on non-opted-in apps.
     */
    private void applyMaxRefreshRate() {
        try {
            Display display = currentDisplay();
            if (display == null) return;
            Display.Mode[] modes = display.getSupportedModes();
            if (modes == null || modes.length == 0) return;
            Display.Mode current = null;
            try { current = display.getMode(); } catch (Throwable ignored) {}
            Display.Mode best = null;
            float bestRate = 0f;
            if (current != null) {
                for (Display.Mode m : modes) {
                    if (m.getPhysicalWidth() != current.getPhysicalWidth() || m.getPhysicalHeight() != current.getPhysicalHeight()) continue;
                    float rate = modeRefreshRate(m);
                    if (rate > bestRate + 0.01f) {
                        bestRate = rate;
                        best = m;
                    }
                }
            }
            if (best == null) {
                for (Display.Mode m : modes) {
                    float rate = modeRefreshRate(m);
                    if (rate > bestRate + 0.01f) {
                        bestRate = rate;
                        best = m;
                    }
                }
            }
            lastRequestedRefreshRate = bestRate;
            if (best != null && bestRate > 60.01f) {
                WindowManager.LayoutParams lp = getWindow().getAttributes();
                boolean changed = false;
                if (lp.preferredDisplayModeId != best.getModeId()) {
                    lp.preferredDisplayModeId = best.getModeId();
                    changed = true;
                }
                if (Math.abs(lp.preferredRefreshRate - bestRate) > 0.01f) {
                    lp.preferredRefreshRate = bestRate;
                    changed = true;
                }
                if (changed) getWindow().setAttributes(lp);
            }
        } catch (Throwable ignored) {}
        refreshModeInfo();
        scheduleRefreshInfoRefresh();
    }

    private void refreshModeInfo() {
        try {
            Display display = currentDisplay();
            if (display == null) return;
            Display.Mode mode = display.getMode();
            float currentRate = mode != null ? mode.getRefreshRate() : display.getRefreshRate();
            float maxRate = currentRate;
            Display.Mode[] modes = display.getSupportedModes();
            if (modes != null) {
                for (Display.Mode m : modes) {
                    if (mode != null && (m.getPhysicalWidth() != mode.getPhysicalWidth() || m.getPhysicalHeight() != mode.getPhysicalHeight())) continue;
                    if (m.getRefreshRate() > maxRate) maxRate = m.getRefreshRate();
                }
            }
            JSONObject obj = new JSONObject();
            obj.put("current", Math.round(currentRate * 10.0) / 10.0);
            obj.put("max", Math.round(maxRate * 10.0) / 10.0);
            obj.put("requested", Math.round(lastRequestedRefreshRate * 10.0) / 10.0);
            refreshInfoJson = obj.toString();
        } catch (Throwable ignored) {}
    }

    private void scheduleRefreshInfoRefresh() {
        try {
            if (root == null) return;
            root.postDelayed(new Runnable() {
                @Override
                public void run() {
                    refreshModeInfo();
                }
            }, 700);
        } catch (Throwable ignored) {}
    }

    private void registerDisplayListener() {
        try {
            if (displayManager == null) displayManager = getSystemService(DisplayManager.class);
            if (displayManager == null) return;
            if (displayListener == null) {
                displayListener = new DisplayManager.DisplayListener() {
                    @Override
                    public void onDisplayAdded(int displayId) {}

                    @Override
                    public void onDisplayRemoved(int displayId) {}

                    @Override
                    public void onDisplayChanged(int displayId) {
                        try {
                            Display d = currentDisplay();
                            if (d != null && d.getDisplayId() == displayId) applyMaxRefreshRate();
                        } catch (Throwable ignored) {}
                    }
                };
            }
            displayManager.registerDisplayListener(displayListener, new Handler(Looper.getMainLooper()));
        } catch (Throwable ignored) {}
    }

    private void unregisterDisplayListener() {
        try {
            if (displayManager != null && displayListener != null) {
                displayManager.unregisterDisplayListener(displayListener);
            }
        } catch (Throwable ignored) {}
        displayListener = null;
        displayManager = null;
    }

    private void applyChrome(int bg, boolean dark) {
        getWindow().setBackgroundDrawable(new ColorDrawable(bg));
        if (root != null) root.setBackgroundColor(bg);
        if (webView != null) webView.setBackgroundColor(bg);
        getWindow().setStatusBarColor(Color.TRANSPARENT);
        getWindow().setNavigationBarColor(Color.TRANSPARENT);
        if (Build.VERSION.SDK_INT >= 29) {
            getWindow().setNavigationBarContrastEnforced(false);
        }
        int flags = getWindow().getDecorView().getSystemUiVisibility();
        int lightFlags = View.SYSTEM_UI_FLAG_LIGHT_STATUS_BAR;
        if (Build.VERSION.SDK_INT >= 26) lightFlags |= View.SYSTEM_UI_FLAG_LIGHT_NAVIGATION_BAR;
        if (dark) flags &= ~lightFlags;
        else flags |= lightFlags;
        getWindow().getDecorView().setSystemUiVisibility(flags);
    }

    private void dispatchSafeArea() {
        if (!pageLoaded || webView == null) return;
        float density = getResources().getDisplayMetrics().density;
        if (density <= 0f) density = 1f;
        final int topDp = Math.round(safeTopPx / density);
        final int bottomDp = Math.round(safeBottomPx / density);
        final String script = "window._setSafeArea && window._setSafeArea(" + topDp + "," + bottomDp + ")";
        webView.post(new Runnable() {
            @Override
            public void run() {
                if (webView != null) webView.evaluateJavascript(script, null);
            }
        });
    }

    private void sendAiResult(final boolean ok, final int status, final String body, final String error) {
        runOnUiThread(new Runnable() {
            @Override
            public void run() {
                try {
                    JSONObject obj = new JSONObject();
                    obj.put("ok", ok);
                    obj.put("status", status);
                    obj.put("body", body == null ? "" : body);
                    obj.put("error", error == null ? "" : error);
                    String script = "window._aiResult && window._aiResult(" + obj.toString() + ")";
                    webView.evaluateJavascript(script, null);
                } catch (Exception e) { }
            }
        });
    }

    private void sendOcrResult(final boolean ok, final String text, final String error) {
        runOnUiThread(new Runnable() {
            @Override
            public void run() {
                try {
                    JSONObject obj = new JSONObject();
                    obj.put("ok", ok);
                    obj.put("text", text == null ? "" : text);
                    obj.put("error", error == null ? "" : error);
                    String script = "window._ocrResult && window._ocrResult(" + obj.toString() + ")";
                    webView.evaluateJavascript(script, null);
                } catch (Exception e) { }
            }
        });
    }

    private String recognizeUri(Uri uri, String name, int from, int to) throws Exception {
        String lower = name == null ? "" : name.toLowerCase();
        String mime = getContentResolver().getType(uri);
        if (lower.endsWith(".pdf") || "application/pdf".equals(mime)) return recognizePdf(uri, from, to);
        return recognizeImage(uri);
    }

    private String recognizeImage(Uri uri) throws Exception {
        InputStream is = null;
        Bitmap bitmap = null;
        try {
            is = getContentResolver().openInputStream(uri);
            if (is == null) throw new Exception("打不开图片");
            bitmap = BitmapFactory.decodeStream(is);
        } finally {
            if (is != null) { try { is.close(); } catch (Exception ignored) {} }
        }
        if (bitmap == null) throw new Exception("图片解析失败");
        try {
            return recognizeBitmap(bitmap);
        } finally {
            bitmap.recycle();
        }
    }

    private String recognizeBitmap(Bitmap source) throws Exception {
        Bitmap scaled = null;
        Bitmap work = source;
        TextRecognizer recognizer = null;
        try {
            int max = 2200;
            int w = source.getWidth(), h = source.getHeight();
            if (Math.max(w, h) > max) {
                float scale = (float) max / Math.max(w, h);
                scaled = Bitmap.createScaledBitmap(source, Math.max(1, Math.round(w * scale)), Math.max(1, Math.round(h * scale)), true);
                work = scaled;
            }
            recognizer = TextRecognition.getClient(new ChineseTextRecognizerOptions.Builder().build());
            Text result = Tasks.await(recognizer.process(InputImage.fromBitmap(work, 0)));
            return result.getText();
        } finally {
            if (recognizer != null) { try { recognizer.close(); } catch (Exception ignored) {} }
            if (scaled != null) { try { scaled.recycle(); } catch (Exception ignored) {} }
        }
    }

    private String recognizePdf(Uri uri, int from, int to) throws Exception {
        ParcelFileDescriptor pfd = null;
        PdfRenderer renderer = null;
        try {
            pfd = getContentResolver().openFileDescriptor(uri, "r");
            if (pfd == null) throw new Exception("打不开 PDF");
            renderer = new PdfRenderer(pfd);
            StringBuilder out = new StringBuilder();
            int total = renderer.getPageCount();
            int start = Math.max(0, from - 1);
            int end = to > 0 ? Math.min(total, to) : Math.min(total, start + 10);
            if (start >= total) throw new Exception("PDF 页码超出范围，共 " + total + " 页");
            if (end <= start) end = Math.min(total, start + 1);
            for (int i = start; i < end; i++) {
                PdfRenderer.Page page = renderer.openPage(i);
                Bitmap bitmap = null;
                try {
                    int width = 1400;
                    int height = Math.max(1, Math.round(width * (float) page.getHeight() / page.getWidth()));
                    bitmap = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888);
                    Canvas canvas = new Canvas(bitmap);
                    canvas.drawColor(Color.WHITE);
                    page.render(bitmap, null, null, PdfRenderer.Page.RENDER_MODE_FOR_DISPLAY);
                    String pageText = recognizeBitmap(bitmap);
                    if (pageText != null && !pageText.trim().isEmpty()) {
                        out.append(pageText.trim()).append("\n\n");
                    }
                } finally {
                    if (bitmap != null) { try { bitmap.recycle(); } catch (Exception ignored) {} }
                    page.close();
                }
            }
            if (end < total) {
                out.append("（仅识别了第 ").append(start + 1).append("–").append(end).append(" 页，共 ").append(total).append(" 页）");
            }
            return out.toString().trim();
        } finally {
            if (renderer != null) { try { renderer.close(); } catch (Exception ignored) {} }
            if (pfd != null) { try { pfd.close(); } catch (Exception ignored) {} }
        }
    }

    private static List<InetAddress> dohLookup(String hostname, String dohHost) throws Exception {
        Exception last = null;
        for (String type : new String[]{"A", "AAAA"}) {
            try {
                List<InetAddress> addrs = dohLookupType(hostname, dohHost, type);
                if (addrs != null && !addrs.isEmpty()) return addrs;
            } catch (Exception e) {
                last = e;
            }
        }
        if (last != null) throw last;
        throw new Exception("DoH 未返回地址");
    }

    private static List<InetAddress> dohLookupType(String hostname, String dohHost, String type) throws Exception {
        HttpUrl base = HttpUrl.parse("https://" + dohHost + "/resolve");
        if (base == null) throw new Exception("DoH 地址无效");
        HttpUrl url = base.newBuilder()
                .addQueryParameter("name", hostname)
                .addQueryParameter("type", type)
                .build();
        Request request = new Request.Builder()
                .url(url)
                .header("Accept", "application/dns-json")
                .build();
        try (Response response = DOH_CLIENT.newCall(request).execute()) {
            ResponseBody rb = response.body();
            if (!response.isSuccessful() || rb == null) throw new Exception("DoH HTTP " + response.code());
            JSONObject obj = new JSONObject(rb.string());
            JSONArray answers = obj.optJSONArray("Answer");
            List<InetAddress> out = new ArrayList<InetAddress>();
            if (answers != null) {
                for (int i = 0; i < answers.length(); i++) {
                    JSONObject item = answers.optJSONObject(i);
                    if (item == null) continue;
                    int t = item.optInt("type", 0);
                    String data = item.optString("data", "");
                    if ((t == 1 || t == 28) && data.length() > 0) {
                        try {
                            out.add(InetAddress.getByName(data));
                        } catch (Exception ignored) { }
                    }
                }
            }
            if (out.isEmpty()) throw new Exception("DoH 未返回可用地址");
            return out;
        }
    }

    private class Bridge {
        @JavascriptInterface
        public void haptic() {
            runOnUiThread(new Runnable() {
                @Override
                public void run() {
                    if (webView != null) webView.performHapticFeedback(HapticFeedbackConstants.KEYBOARD_TAP);
                }
            });
        }

        @JavascriptInterface
        public void checkUpdate(final String mode) {
            final boolean manual = "manual".equals(mode);
            runOnUiThread(new Runnable() {
                @Override
                public void run() {
                    checkForUpdate(manual);
                }
            });
        }

        @JavascriptInterface
        public String appVersion() {
            return BuildConfig.VERSION_NAME;
        }

        @JavascriptInterface
        public String screenRefreshInfo() {
            return refreshInfoJson == null ? "" : refreshInfoJson;
        }

        @JavascriptInterface
        public void releaseMemory() {
            runOnUiThread(new Runnable() {
                @Override
                public void run() {
                    if (webView != null) {
                        try { webView.clearCache(false); } catch (Exception ignored) {}
                        try { webView.clearCache(true); } catch (Exception ignored) {}
                    }
                }
            });
        }

        @JavascriptInterface
        public void setChrome(final String color, final boolean dark) {
            int parsedBg;
            try {
                parsedBg = Color.parseColor(color);
            } catch (Exception e) {
                parsedBg = dark ? Color.parseColor("#0F1420") : Color.parseColor("#F4F6FB");
            }
            final int bg = parsedBg;
            runOnUiThread(new Runnable() {
                @Override
                public void run() {
                    applyChrome(bg, dark);
                }
            });
        }

        @JavascriptInterface
        public void saveText(final String name, final String text) {
            pendingName = name;
            pendingText = text;
            runOnUiThread(new Runnable() {
                @Override
                public void run() {
                    String n = (name == null || name.trim().isEmpty()) ? "download.txt" : name.trim();
                    Intent intent = new Intent(Intent.ACTION_CREATE_DOCUMENT);
                    intent.addCategory(Intent.CATEGORY_OPENABLE);
                    String lower = n.toLowerCase();
                    intent.setType(lower.endsWith(".json") ? "application/json" : "text/plain");
                    intent.putExtra(Intent.EXTRA_TITLE, n);
                    try {
                        startActivityForResult(intent, REQUEST_SAVE);
                    } catch (Exception e) {
                        pendingName = null;
                        pendingText = null;
                        Toast.makeText(MainActivity.this, "无法打开保存位置", Toast.LENGTH_SHORT).show();
                    }
                }
            });
        }

        @JavascriptInterface
        public void ocrLastFile(final String name) {
            ocrLastFile(name, "1", "10");
        }

        @JavascriptInterface
        public void ocrLastFile(final String name, final String from, final String to) {
            final Uri uri = lastPickedUri;
            if (uri == null) {
                sendOcrResult(false, "", "没有拿到文件");
                return;
            }
            int pf = 1, pt = 10;
            try { pf = Integer.parseInt(from); } catch (Exception ignored) {}
            try { pt = Integer.parseInt(to); } catch (Exception ignored) {}
            final int pageFrom = Math.max(1, pf);
            final int pageTo = Math.max(pageFrom, pt);
            new Thread(new Runnable() {
                @Override
                public void run() {
                    try {
                        String result = recognizeUri(uri, name, pageFrom, pageTo);
                        sendOcrResult(true, result, "");
                    } catch (Exception e) {
                        sendOcrResult(false, "", e.getMessage() == null ? "OCR 识别失败" : e.getMessage());
                    }
                }
            }).start();
        }

        @JavascriptInterface
        public void aiRequest(final String url, final String key, final String body) {
            new Thread(new Runnable() {
                @Override
                public void run() {
                    int status = 0;
                    String response = "";
                    String error = "";
                    try {
                        Request.Builder rb = new Request.Builder()
                                .url(url)
                                .header("Accept", "application/json")
                                .header("User-Agent", "Qiantidu/1.0")
                                .post(RequestBody.create(body == null ? "" : body, JSON_MEDIA));
                        if (key != null && !key.isEmpty()) {
                            rb.header("Authorization", "Bearer " + key);
                        }
                        Request req = rb.build();
                        try (Response resp = AI_CLIENT.newCall(req).execute()) {
                            status = resp.code();
                            ResponseBody rb2 = resp.body();
                            response = rb2 == null ? "" : rb2.string();
                        }
                    } catch (Exception e) {
                        error = e.getMessage() == null ? "网络请求失败" : e.getMessage();
                    }
                    sendAiResult(error.isEmpty() && status >= 200 && status < 300, status, response, error);
                }
            }).start();
        }
    }
}
EOF

# Build the signed release APK.
gradle assembleRelease --no-daemon --stacktrace
