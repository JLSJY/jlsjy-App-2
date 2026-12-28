#!/usr/bin/env bash
set -euo pipefail

# The release signing key is supplied by GitHub Actions Secrets and must never
# be committed. Set KEYSTORE_BASE64, KEYSTORE_PASSWORD, KEY_ALIAS and
# KEY_PASSWORD in the repository's Actions secrets.
if [ -z "${KEYSTORE_BASE64:-}" ]; then
  echo "Missing KEYSTORE_BASE64. Add it in GitHub Settings > Secrets and variables > Actions." >&2
  exit 1
fi
if [ -z "${KEYSTORE_PASSWORD:-}" ] || [ -z "${KEY_ALIAS:-}" ] || [ -z "${KEY_PASSWORD:-}" ]; then
  echo "Missing KEYSTORE_PASSWORD, KEY_ALIAS or KEY_PASSWORD (GitHub Actions secrets)." >&2
  exit 1
fi
cleanup_signing_key() { rm -f jlsjy.p12; }
trap cleanup_signing_key EXIT
trap 'exit 129' HUP
trap 'exit 130' INT
trap 'exit 143' TERM
OLD_UMASK="$(umask)"
umask 077
printf '%s' "$KEYSTORE_BASE64" | tr -d '\r\n \t' | base64 -d > jlsjy.p12
if [ ! -s jlsjy.p12 ]; then
  echo "Failed to decode KEYSTORE_BASE64." >&2
  exit 1
fi
chmod 600 jlsjy.p12 2>/dev/null || true
umask "$OLD_UMASK"

# Generate the Android project files.
HTML_FILE=""
for f in 千题渡.html app.html; do
  if [ -f "$f" ]; then HTML_FILE="$f"; break; fi
done
if [ -z "$HTML_FILE" ]; then
  echo "Missing HTML file. Put 千题渡.html in the repository root (do not rely on template.html being picked automatically)."
  exit 1
fi
ICON_FILE=""
for f in icon.png icon.jpg icon.jpeg; do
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
python3 - <<'PYCSP'
import base64, hashlib, re, sys
p = 'app/src/main/assets/index.html'
s = open(p, encoding='utf-8').read()
scripts = re.findall(r'<script(?:\s[^>]*)?>([\s\S]*?)</script>', s, flags=re.I)
external = re.findall(r'<script[^>]*\bsrc\s*=', s, flags=re.I)
if external or len(scripts) != 1 or '<meta charset="UTF-8">' not in s or 'http-equiv="Content-Security-Policy"' in s:
    print('CSP 注入校验失败：内联脚本数=%d，外部脚本数=%d，charset/CSP 锚点异常' % (len(scripts), len(external)), file=sys.stderr)
    sys.exit(1)
h = base64.b64encode(hashlib.sha256(scripts[0].encode('utf-8')).digest()).decode()
csp = ("default-src 'none'; script-src 'sha256-" + h + "'; style-src 'unsafe-inline'; "
       "img-src 'self' file: data: blob: https:; font-src 'self' data:; "
       "connect-src https://jlsjy.github.io https://raw.githubusercontent.com https://gh-proxy.com https://gh-proxy.org https://ghfast.top https://ghproxy.net; "
       "object-src 'none'; base-uri 'none'; form-action 'none'; frame-src 'none'; child-src 'none'")
s = s.replace('<meta charset="UTF-8">', '<meta charset="UTF-8">\n<meta http-equiv="Content-Security-Policy" content="' + csp + '">', 1)
open(p, 'w', encoding='utf-8').write(s)
PYCSP
if [ -f guide-api.jpg ]; then cp guide-api.jpg app/src/main/assets/guide-api.jpg; fi
rm -f app/src/main/res/drawable/splash.jpg app/src/main/res/drawable-night/splash.jpg
convert "$SPLASH_LIGHT_FILE" -auto-orient -resize '2880x2880>' -quality 90 app/src/main/res/drawable-nodpi/splash_tablet.jpg
convert "$SPLASH_DARK_FILE" -auto-orient -resize '2880x2880>' -quality 90 app/src/main/res/drawable-nodpi/splash_tablet_dark.jpg
convert "$SPLASH_PHONE_LIGHT_FILE" -auto-orient -resize '2880x2880>' -quality 90 app/src/main/res/drawable-nodpi/splash_phone.jpg
convert "$SPLASH_PHONE_DARK_FILE" -auto-orient -resize '2880x2880>' -quality 90 app/src/main/res/drawable-nodpi/splash_phone_dark.jpg

convert "$ICON_FILE" -auto-orient -resize '48x48^' -gravity center -extent 48x48 app/src/main/res/mipmap-mdpi/ic_launcher.png
convert "$ICON_FILE" -auto-orient -resize '72x72^' -gravity center -extent 72x72 app/src/main/res/mipmap-hdpi/ic_launcher.png
convert "$ICON_FILE" -auto-orient -resize '96x96^' -gravity center -extent 96x96 app/src/main/res/mipmap-xhdpi/ic_launcher.png
convert "$ICON_FILE" -auto-orient -resize '144x144^' -gravity center -extent 144x144 app/src/main/res/mipmap-xxhdpi/ic_launcher.png
convert "$ICON_FILE" -auto-orient -resize '192x192^' -gravity center -extent 192x192 app/src/main/res/mipmap-xxxhdpi/ic_launcher.png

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
def updateRepoRaw = System.getenv("GITHUB_REPOSITORY") ?: ""
def updateRepo = (updateRepoRaw ==~ /^[A-Za-z0-9_.-]+\/[A-Za-z0-9_.-]+$/) ? updateRepoRaw : ""

android {
    namespace 'com.jlsjy.app'
    compileSdk 34

    defaultConfig {
        applicationId "com.jlsjy.app"
        minSdk 26
        targetSdk 34
        versionCode buildNumber
        versionName "1.0." + buildNumber
        buildConfigField "String", "UPDATE_REPO", groovy.json.JsonOutput.toJson(updateRepo)
        // Keep the APK small: the tablet/phone builds are 64-bit ARM. The
        // Chinese OCR model below already recognizes both Chinese and Latin,
        // so the separate Latin-only ML Kit artifact is not needed.
        ndk {
            abiFilters 'arm64-v8a'
        }
    }

    signingConfigs {
        release {
            storeFile rootProject.file("jlsjy.p12")
            storeType "PKCS12"
            storePassword System.getenv("KEYSTORE_PASSWORD")
            keyAlias System.getenv("KEY_ALIAS")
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
        checkReleaseBuilds true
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
    implementation 'com.google.mlkit:text-recognition-chinese:16.0.1'
}
EOF

cat > app/src/main/res/values/styles.xml <<'EOF'
<?xml version="1.0" encoding="utf-8"?>
<resources>
    <color name="splash_bg">#F7F6F2</color>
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
    <color name="splash_bg">#151918</color>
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
    <uses-permission android:name="android.permission.POST_NOTIFICATIONS" />
    <uses-permission android:name="android.permission.FOREGROUND_SERVICE" />
    <uses-permission android:name="android.permission.FOREGROUND_SERVICE_DATA_SYNC" />
    <application
        android:label="千题渡"
        android:icon="@mipmap/ic_launcher"
        android:allowBackup="false"
        android:hardwareAccelerated="true"
        android:usesCleartextTraffic="false"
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
        <service
            android:name=".UpdateService"
            android:exported="false"
            android:foregroundServiceType="dataSync" />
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
    <cache-path name="shared" path="shared/" />
    <!-- Must be a directory root (with trailing slash), never the .apk file itself:
         FileProvider does path.substring(rootPath.length() + 1), which throws
         StringIndexOutOfBoundsException when rootPath equals the file path. -->
    <external-files-path name="update_apk" path="Download/" />
</paths>
EOF

cat > app/src/main/java/com/jlsjy/app/MainActivity.java <<'EOF'
package com.jlsjy.app;

import android.Manifest;
import android.app.Activity;
import android.app.AlertDialog;
import android.app.DownloadManager;
import android.app.NotificationManager;
import android.content.ClipData;
import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.content.IntentFilter;
import android.content.DialogInterface;
import android.content.SharedPreferences;
import android.content.ComponentCallbacks2;
import android.content.pm.PackageInfo;
import android.content.pm.PackageManager;
import android.content.pm.Signature;
import android.content.res.Configuration;
import android.database.Cursor;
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
import android.os.Environment;
import android.os.Handler;
import android.os.Looper;
import android.os.ParcelFileDescriptor;
import android.os.PowerManager;
import android.os.SystemClock;
import android.provider.Settings;
import android.view.Display;
import android.view.ActionMode;
import android.view.HapticFeedbackConstants;
import android.view.View;
import android.view.ViewGroup;
import android.view.WindowInsets;
import android.view.WindowManager;
import android.webkit.JavascriptInterface;
import android.webkit.JsResult;
import android.webkit.ValueCallback;
import android.webkit.WebChromeClient;
import android.webkit.WebResourceRequest;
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
import java.util.HashSet;
import java.util.List;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.atomic.AtomicBoolean;
import java.util.concurrent.atomic.AtomicInteger;
import java.util.concurrent.atomic.AtomicReference;
import java.io.BufferedReader;
import java.io.ByteArrayOutputStream;
import java.io.File;
import java.io.FileInputStream;
import java.io.FileOutputStream;
import java.io.InputStream;
import java.io.InputStreamReader;
import java.io.OutputStream;
import java.net.HttpURLConnection;
import java.net.URL;
import java.nio.charset.StandardCharsets;
import okhttp3.Call;
import okhttp3.Interceptor.Chain;
import okhttp3.Dns;
import okhttp3.HttpUrl;
import okhttp3.Interceptor;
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
    private volatile String currentPageUrl = "file:///android_asset/index.html";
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
    private DownloadManager downloadManager;
    private long updateDownloadId = -1L;
    private boolean updateDownloadReceiverRegistered = false;
    private BroadcastReceiver updateDownloadReceiver;
    private boolean pendingDownloadAfterPermission = false;
    private boolean updateChecking = false;
    private boolean manualCheckPending = false;
    private boolean updateDownloading = false;
    private int pendingDownloadTargetVersion = 0;
    private long lastHighRefreshRequestAt = 0L;
    private long watchDownloadId = -1L;
    private long watchLastBytes = -1L;
    private long watchLastProgressAt = 0L;
    private static final long UPDATE_STALL_TIMEOUT_MS = 25000L;
    private final java.util.concurrent.atomic.AtomicInteger aiRequestSeq = new java.util.concurrent.atomic.AtomicInteger(0);
    private volatile Call aiActiveCall = null;
    private final java.util.concurrent.atomic.AtomicInteger ocrRequestSeq = new java.util.concurrent.atomic.AtomicInteger(0);
    private File pendingInstallApk;
    private long pendingInstallPromptAt = 0L;
    private long pendingInstallSince = 0L;
    private AlertDialog jsAlertDialog;
    private static final int REQUEST_FILE = 1001;
    private static final int REQUEST_SAVE = 1002;
    private static final int REQUEST_NOTIFY = 1003;
    private static final String[] UPDATE_MIRROR_PREFIXES = {
            "https://gh-proxy.com/",
            "https://gh-proxy.org/",
            "https://ghfast.top/",
            "https://ghproxy.net/"
    };
    private static final MediaType JSON_MEDIA = MediaType.parse("application/json; charset=utf-8");
    private static final OkHttpClient DOH_CLIENT = new OkHttpClient.Builder()
            .connectTimeout(6, TimeUnit.SECONDS)
            .readTimeout(6, TimeUnit.SECONDS)
            .writeTimeout(6, TimeUnit.SECONDS)
            .build();
    private static boolean isNonPublicIp(InetAddress addr) {
        if (addr == null) return true;
        if (addr.isAnyLocalAddress() || addr.isLoopbackAddress() || addr.isLinkLocalAddress()
                || addr.isSiteLocalAddress() || addr.isMulticastAddress()) return true;
        byte[] raw = addr.getAddress();
        if (raw != null && raw.length == 4) {
            int b0 = raw[0] & 0xff, b1 = raw[1] & 0xff;
            if (b0 == 0) return true;
            if (b0 == 100 && b1 >= 64 && b1 <= 127) return true;
            if (b0 == 198 && (b1 == 18 || b1 == 19)) return true;
        }
        if (raw != null && raw.length == 16) {
            int b0 = raw[0] & 0xff;
            if (b0 == 0xfc || b0 == 0xfd) return true;
        }
        return false;
    }

    private static List<InetAddress> filterPublicAddresses(List<InetAddress> addrs) throws UnknownHostException {
        List<InetAddress> out = new ArrayList<InetAddress>();
        if (addrs != null) {
            for (int i = 0; i < addrs.size(); i++) {
                InetAddress a = addrs.get(i);
                if (!isNonPublicIp(a)) out.add(a);
            }
        }
        if (out.isEmpty()) throw new UnknownHostException("解析结果指向内网或本机地址，已拒绝连接");
        return out;
    }

    private static final Dns AI_DNS = new Dns() {
        @Override
        public List<InetAddress> lookup(String hostname) throws UnknownHostException {
            List<InetAddress> system = null;
            try { system = Dns.SYSTEM.lookup(hostname); } catch (Exception ignored) { }
            if (system != null && !system.isEmpty()) return filterPublicAddresses(system);
            Exception last = null;
            for (String dohHost : new String[]{"223.5.5.5", "223.6.6.6"}) {
                try {
                    List<InetAddress> addrs = dohLookup(hostname, dohHost);
                    if (addrs != null && !addrs.isEmpty()) return filterPublicAddresses(addrs);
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
    private static final Interceptor AI_SSRF_GUARD = new Interceptor() {
        @Override
        public Response intercept(Chain chain) throws java.io.IOException {
            Request req = chain.request();
            if (!"https".equalsIgnoreCase(req.url().scheme()) || !isAllowedAiUrl(req.url().toString())) {
                throw new java.io.IOException("API 地址必须为公网 https:// 地址（禁止明文与内网地址）");
            }
            return chain.proceed(req);
        }
    };
    private static final OkHttpClient AI_CLIENT = new OkHttpClient.Builder()
            .dns(AI_DNS)
            .addNetworkInterceptor(AI_SSRF_GUARD)
            .followSslRedirects(false)
            .connectTimeout(30, TimeUnit.SECONDS)
            .readTimeout(180, TimeUnit.SECONDS)
            .writeTimeout(30, TimeUnit.SECONDS)
            .build();
    private static final OkHttpClient UPDATE_CLIENT = new OkHttpClient.Builder()
            .dns(AI_DNS)
            .connectTimeout(6, TimeUnit.SECONDS)
            .readTimeout(18, TimeUnit.SECONDS)
            .writeTimeout(10, TimeUnit.SECONDS)
            .callTimeout(30, TimeUnit.SECONDS)
            .build();

    private static final OkHttpClient UPDATE_CHECK_CLIENT = new OkHttpClient.Builder()
            .dns(AI_DNS)
            .connectTimeout(5, TimeUnit.SECONDS)
            .readTimeout(10, TimeUnit.SECONDS)
            .writeTimeout(8, TimeUnit.SECONDS)
            .callTimeout(12, TimeUnit.SECONDS)
            .build();

    private static final OkHttpClient PAPER_CLIENT = new OkHttpClient.Builder()
            .dns(AI_DNS)
            .addNetworkInterceptor(AI_SSRF_GUARD)
            .connectTimeout(6, TimeUnit.SECONDS)
            .readTimeout(12, TimeUnit.SECONDS)
            .writeTimeout(8, TimeUnit.SECONDS)
            .callTimeout(14, TimeUnit.SECONDS)
            .build();

    private static boolean isAllowedPaperUrl(String raw) {
        if (raw == null || raw.length() < 20 || raw.length() > 2048 || raw.indexOf("..") >= 0) return false;
        return raw.startsWith("https://jlsjy.github.io/qiantidu-exams/")
            || raw.startsWith("https://raw.githubusercontent.com/JLSJY/qiantidu-exams/main/")
            || raw.startsWith("https://gh-proxy.com/https://raw.githubusercontent.com/JLSJY/qiantidu-exams/main/");
    }

    static OkHttpClient updateDownloadClient() {
        return UPDATE_CLIENT.newBuilder()
                .connectTimeout(12, TimeUnit.SECONDS)
                .readTimeout(30, TimeUnit.SECONDS)
                .writeTimeout(10, TimeUnit.SECONDS)
                .callTimeout(0, TimeUnit.MILLISECONDS)
                .build();
    }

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
                // 安全区只跟随状态栏/导航栏；键盘(IME) inset 不能再塞进 --safe-bottom，
                // 否则 adjustResize 已经缩小的 WebView 里，底部栏还会被再抬高一次键盘高度，
                // 表现为输入时“上一题/下一题”跑到屏幕中间盖住输入框。
                if (Build.VERSION.SDK_INT >= 30) {
                    android.graphics.Insets bars = insets.getInsets(WindowInsets.Type.systemBars());
                    safeTopPx = bars.top;
                    safeBottomPx = bars.bottom;
                } else {
                    safeTopPx = insets.getSystemWindowInsetTop();
                    safeBottomPx = insets.getStableInsetBottom();
                }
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
        settings.setDisplayZoomControls(false);
        settings.setUseWideViewPort(false);
        settings.setLoadWithOverviewMode(false);
        settings.setAllowFileAccessFromFileURLs(false);
        settings.setAllowUniversalAccessFromFileURLs(false);
        WebView.setWebContentsDebuggingEnabled(false);

        webView.addJavascriptInterface(new Bridge(), "AndroidApp");
        webView.setWebViewClient(new WebViewClient() {
            @Override
            public boolean shouldOverrideUrlLoading(WebView view, WebResourceRequest request) {
                try {
                    if (request != null && !request.isForMainFrame()) return true;
                    Uri uri = request == null ? null : request.getUrl();
                    if (uri == null) return true;
                    String scheme = uri.getScheme();
                    if ("about".equals(scheme)) return "about:blank".equals(uri.toString()) ? false : true;
                    if ("file".equals(scheme) && uri.toString().startsWith("file:///android_asset/")) return false;
                } catch (Exception ignored) {}
                return true;
            }

            @Override
            public boolean shouldOverrideUrlLoading(WebView view, String url) {
                try {
                    Uri uri = url == null ? null : Uri.parse(url);
                    if (uri == null) return true;
                    String scheme = uri.getScheme();
                    if ("about".equals(scheme)) return "about:blank".equals(uri.toString()) ? false : true;
                    if ("file".equals(scheme) && uri.toString().startsWith("file:///android_asset/")) return false;
                } catch (Exception ignored) {}
                return true;
            }

            @Override
            public void onPageStarted(WebView view, String url, Bitmap favicon) {
                super.onPageStarted(view, url, favicon);
                currentPageUrl = url;
                pageLoaded = false;
            }

            @Override
            public void onPageFinished(WebView view, String url) {
                currentPageUrl = url;
                pageLoaded = true;
                maybeHideSplash();
                dispatchSafeArea();
                view.postDelayed(new Runnable() {
                    @Override public void run() {
                        if (webView != null && pageLoaded) dispatchSafeArea();
                    }
                }, 350L);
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
                try {
                    if (jsAlertDialog != null && jsAlertDialog.isShowing()) jsAlertDialog.dismiss();
                    jsAlertDialog = new AlertDialog.Builder(MainActivity.this)
                            .setMessage(message)
                            .setPositiveButton("确定", null)
                            .setOnDismissListener(new DialogInterface.OnDismissListener() {
                                @Override
                                public void onDismiss(DialogInterface dialog) {
                                    if (jsAlertDialog == dialog) jsAlertDialog = null;
                                }
                            })
                            .show();
                } catch (Exception ignored) {}
                result.cancel();
                return true;
            }
        });

        webView.loadUrl("file:///android_asset/index.html");
    }

    private void reportTextSaved(final boolean ok) {
        try {
            if (webView != null) {
                webView.evaluateJavascript("window.__onTextSaved && window.__onTextSaved(" + (ok ? "true" : "false") + ")", null);
            }
        } catch (Exception ignored) {}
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
            final String content = pendingText;
            final Uri targetUri = (resultCode == RESULT_OK && data != null) ? data.getData() : null;
            pendingName = null;
            pendingText = null;
            if (content == null) return;
            if (targetUri == null) {
                reportTextSaved(false);
                return;
            }
            new Thread(new Runnable() {
                @Override
                public void run() {
                    boolean saved = false;
                    String errMsg = "";
                    OutputStream os = null;
                    try {
                        os = getContentResolver().openOutputStream(targetUri, "wt");
                        if (os == null) os = getContentResolver().openOutputStream(targetUri);
                        if (os == null) throw new Exception("无法打开文件");
                        os.write(content.getBytes(StandardCharsets.UTF_8));
                        os.flush();
                        saved = true;
                    } catch (Exception e) {
                        errMsg = e.getMessage() == null ? "" : e.getMessage();
                    } finally {
                        if (os != null) {
                            try { os.close(); } catch (Exception ignored) {}
                        }
                    }
                    final boolean okSaved = saved;
                    final String errFinal = errMsg;
                    runOnUiThread(new Runnable() {
                        @Override
                        public void run() {
                            if (okSaved) Toast.makeText(MainActivity.this, "已保存", Toast.LENGTH_SHORT).show();
                            else Toast.makeText(MainActivity.this, "保存失败" + (errFinal.isEmpty() ? "" : "：" + errFinal), Toast.LENGTH_LONG).show();
                            reportTextSaved(okSaved);
                        }
                    });
                }
            }).start();
        }
    }

    @Override
    public void onRequestPermissionsResult(int requestCode, String[] permissions, int[] grantResults) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults);
        if (requestCode == REQUEST_NOTIFY && pendingDownloadAfterPermission) {
            pendingDownloadAfterPermission = false;
            try {
                if (Build.VERSION.SDK_INT >= 33
                        && checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) {
                    Toast.makeText(this, "未开启通知权限：后台下载时通知栏不会显示进度，但下载会继续。", Toast.LENGTH_LONG).show();
                }
            } catch (Exception ignored) {}
            startBackgroundUpdateDownload();
        }
    }

    @Override
    public void onBackPressed() {
        if (webView == null) {
            super.onBackPressed();
            return;
        }
        try {
            webView.evaluateJavascript("window.__androidBack ? !!window.__androidBack() : false", new ValueCallback<String>() {
                @Override
                public void onReceiveValue(String value) {
                    if (isFinishing() || isDestroyed()) return;
                    if ("true".equals(value) || "\"true\"".equals(value)) return;
                    if (webView != null && webView.canGoBack()) {
                        webView.goBack();
                        return;
                    }
                    finish();
                }
            });
        } catch (Exception e) {
            if (webView.canGoBack()) {
                webView.goBack();
                return;
            }
            super.onBackPressed();
        }
    }

    @Override
    public void onActionModeStarted(ActionMode mode) {
        super.onActionModeStarted(mode);
        if (mode == null || webView == null) return;
        final ActionMode actionMode = mode;
        webView.postDelayed(new Runnable() {
            @Override
            public void run() {
                try {
                    if (webView == null) { actionMode.finish(); return; }
                    webView.evaluateJavascript("(function(){function editable(e){if(!e)return false;if(e.isContentEditable)return true;var t=(e.tagName||'').toUpperCase();return t==='INPUT'||t==='TEXTAREA'||t==='SELECT';}var a=document.activeElement;if(editable(a))return true;var s=window.getSelection&&window.getSelection();var n=s&&s.anchorNode;var e=n&&(n.nodeType===1?n:n.parentElement);while(e){if(editable(e))return true;e=e.parentElement;}return false;})()", new ValueCallback<String>() {
                        @Override
                        public void onReceiveValue(String value) {
                            if (!"true".equals(value)) {
                                try { actionMode.finish(); } catch (Exception ignored) {}
                            }
                        }
                    });
                } catch (Exception e) {
                    try { actionMode.finish(); } catch (Exception ignored) {}
                }
            }
        }, 80);
    }

    @Override
    protected void onPause() {
        unregisterUpdateDownloadReceiver();
        if (webView != null) { try { webView.onPause(); } catch (Exception ignored) {} }
        super.onPause();
    }

    @Override
    protected void onResume() {
        super.onResume();
        dispatchSafeArea();
        registerUpdateDownloadReceiver();
        cleanupLegacyUpdateCache();
        resumePendingUpdateDownload();
        applyMaxRefreshRate();
        if (webView != null) { try { webView.onResume(); } catch (Exception ignored) {} }
        if (webView != null) {
            try { webView.evaluateJavascript("window.__resumeUpdateCheck && window.__resumeUpdateCheck()", null); }
            catch (Exception ignored) {}
        }
        if (pendingInstallApk != null) {
            try {
                if (System.currentTimeMillis() - pendingInstallSince > 10 * 60 * 1000L) {
                    pendingInstallApk = null;
                } else if (getPackageManager().canRequestPackageInstalls()) {
                    File f = pendingInstallApk;
                    pendingInstallApk = null;
                    installApk(f);
                } else if (System.currentTimeMillis() - pendingInstallPromptAt > 30000L) {
                    pendingInstallPromptAt = System.currentTimeMillis();
                    Toast.makeText(this, "尚未允许安装未知应用：请到「设置 → 应用 → 千题渡 → 安装未知应用」开启权限后返回，即可继续安装更新。", Toast.LENGTH_LONG).show();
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

    private boolean isUpdateMirrorEnabled() {
        try {
            return getSharedPreferences("qiantidu_update", MODE_PRIVATE).getBoolean("mirror_update", false);
        } catch (Exception e) {
            return false;
        }
    }

    private List<String> updateDownloadUrls(boolean mirrorEnabled) {
        ArrayList<String> urls = new ArrayList<String>();
        String base = updateBaseUrl();
        if (base.isEmpty()) return urls;
        String official = base + "qiantidu.apk";
        if (mirrorEnabled) {
            for (int i = 0; i < UPDATE_MIRROR_PREFIXES.length; i++) {
                String prefix = UPDATE_MIRROR_PREFIXES[i];
                if (prefix != null && !prefix.isEmpty()) urls.add(prefix + official);
            }
            urls.add(official);
        } else {
            // 关闭镜像加速只是不优先走镜像，不代表官方卡住时永远不换线路。
            // 官方线路长时间没有进度时由下载看门狗切换到下面的镜像线路。
            urls.add(official);
            for (int i = 0; i < UPDATE_MIRROR_PREFIXES.length; i++) {
                String prefix = UPDATE_MIRROR_PREFIXES[i];
                if (prefix != null && !prefix.isEmpty()) urls.add(prefix + official);
            }
        }
        return urls;
    }

    private long probeUpdateSize(String url) {
        if (url == null || url.isEmpty()) return 0L;
        try {
            Request req = new Request.Builder()
                    .url(url)
                    .head()
                    .header("User-Agent", "Qiantidu/" + BuildConfig.VERSION_NAME)
                    .build();
            try (Response resp = UPDATE_CLIENT.newCall(req).execute()) {
                if (resp.isSuccessful()) {
                    String cl = resp.header("Content-Length");
                    if (cl != null) {
                        try {
                            long n = Long.parseLong(cl.trim());
                            if (n > 0L) return n;
                        } catch (Exception ignored) {}
                    }
                }
            }
        } catch (Exception ignored) {}
        try {
            Request req = new Request.Builder()
                    .url(url)
                    .header("Range", "bytes=0-0")
                    .header("User-Agent", "Qiantidu/" + BuildConfig.VERSION_NAME)
                    .build();
            try (Response resp = UPDATE_CLIENT.newCall(req).execute()) {
                String cr = resp.header("Content-Range");
                if (cr != null) {
                    int slash = cr.lastIndexOf('/');
                    if (slash >= 0 && slash + 1 < cr.length()) {
                        String tail = cr.substring(slash + 1).trim();
                        if (!tail.isEmpty() && !"*".equals(tail)) {
                            long n = Long.parseLong(tail);
                            if (n > 0L) return n;
                        }
                    }
                }
                if (resp.code() == 200) {
                    String cl = resp.header("Content-Length");
                    if (cl != null) {
                        long n = Long.parseLong(cl.trim());
                        if (n > 0L) return n;
                    }
                }
            }
        } catch (Exception ignored) {}
        return 0L;
    }

    private String changelogRawUrl() {
        String repo = BuildConfig.UPDATE_REPO == null ? "" : BuildConfig.UPDATE_REPO.trim();
        if (repo.isEmpty()) repo = "JLSJY/jlsjy-App-2";
        return "https://raw.githubusercontent.com/" + repo + "/main/changelog.json?t=" + System.currentTimeMillis();
    }

    private List<String> changelogFetchUrls(boolean mirrorFirst) {
        ArrayList<String> urls = new ArrayList<String>();
        String official = changelogRawUrl();
        ArrayList<String> mirrors = new ArrayList<String>();
        for (int i = 0; i < UPDATE_MIRROR_PREFIXES.length; i++) {
            String prefix = UPDATE_MIRROR_PREFIXES[i];
            if (prefix != null && !prefix.isEmpty()) mirrors.add(prefix + official);
        }
        if (mirrorFirst) {
            urls.addAll(mirrors);
            urls.add(official);
        } else {
            urls.add(official);
            urls.addAll(mirrors);
        }
        return urls;
    }

    private JSONObject fetchChangelogData(boolean mirrorFirst) {
        List<String> urls = changelogFetchUrls(mirrorFirst);
        OkHttpClient client = UPDATE_CHECK_CLIENT.newBuilder()
                .connectTimeout(4, TimeUnit.SECONDS)
                .readTimeout(4, TimeUnit.SECONDS)
                .callTimeout(5, TimeUnit.SECONDS)
                .build();
        long deadline = System.currentTimeMillis() + 12000L;
        for (int i = 0; i < urls.size() && i < 3; i++) {
            if (System.currentTimeMillis() >= deadline) break;
            Call call = null;
            Response resp = null;
            try {
                Request req = new Request.Builder()
                        .url(urls.get(i))
                        .header("User-Agent", "Qiantidu/" + BuildConfig.VERSION_NAME)
                        .header("Cache-Control", "no-cache")
                        .build();
                call = client.newCall(req);
                resp = call.execute();
                if (resp.isSuccessful() && resp.body() != null) {
                    String body = resp.body().string();
                    if (body.length() > 2 && body.length() < 262144) {
                        JSONObject obj = new JSONObject(body);
                        JSONArray arr = obj.optJSONArray("releases");
                        if (arr != null && arr.length() > 0) return obj;
                    }
                }
            } catch (Exception ignored) {
            } finally {
                if (resp != null) { try { resp.close(); } catch (Exception ignored) {} }
                if (call != null) { try { call.cancel(); } catch (Exception ignored) {} }
            }
        }
        return null;
    }

    private String formatReleaseItems(JSONObject entry) {
        if (entry == null) return "";
        StringBuilder sb = new StringBuilder();
        String title = entry.optString("title", "").trim();
        if (!title.isEmpty()) sb.append(title).append("\n");
        JSONArray items = entry.optJSONArray("items");
        if (items != null) {
            for (int i = 0; i < items.length(); i++) {
                String it = items.optString(i, "").trim();
                if (!it.isEmpty()) sb.append("• ").append(it).append("\n");
            }
        }
        String notes = entry.optString("notes", "").trim();
        if (sb.length() == 0 && !notes.isEmpty()) sb.append(notes);
        return sb.toString().trim();
    }

    private String pickChangelogNotes(JSONObject data, int targetCode, String targetName) {
        if (data == null) return "";
        JSONArray arr = data.optJSONArray("releases");
        if (arr == null || arr.length() == 0) return "";
        String cleanName = targetName == null ? "" : targetName.trim();
        JSONObject byCode = null, first = null;
        for (int i = 0; i < arr.length(); i++) {
            JSONObject e = arr.optJSONObject(i);
            if (e == null) continue;
            if (first == null) first = e;
            String v = e.optString("version", "").trim();
            if (!cleanName.isEmpty() && cleanName.equals(v)) {
                String n = formatReleaseItems(e);
                if (!n.isEmpty()) return n;
            }
            int vc = e.optInt("versionCode", 0);
            if (vc > 0 && vc == targetCode && byCode == null) byCode = e;
        }
        if (byCode != null) {
            String n = formatReleaseItems(byCode);
            if (!n.isEmpty()) return n;
        }
        return formatReleaseItems(first);
    }

    private List<String> updateCheckUrls(boolean mirrorPreferred) {
        ArrayList<String> urls = new ArrayList<String>();
        String base = updateBaseUrl();
        if (base.isEmpty()) return urls;
        // Direct github.com is unreachable on many domestic mobile networks. Mirrors
        // may also fetch version.json; safety comes from APK package-name + signing
        // certificate pinning and strict versionCode checks before installation.
        String official = base + "version.json";
        ArrayList<String> mirrors = new ArrayList<String>();
        for (int i = 0; i < UPDATE_MIRROR_PREFIXES.length; i++) {
            String prefix = UPDATE_MIRROR_PREFIXES[i];
            if (prefix != null && !prefix.isEmpty()) mirrors.add(prefix + official);
        }
        if (mirrorPreferred) {
            urls.addAll(mirrors);
            urls.add(official);
        } else {
            urls.add(official);
            urls.addAll(mirrors);
        }
        return urls;
    }

    private void resetUpdateUiJs() {
        try {
            runOnUiThread(new Runnable() {
                @Override public void run() {
                    try {
                        if (webView != null) webView.evaluateJavascript("(window.resetUpdateCheckButton && window.resetUpdateCheckButton());", null);
                    } catch (Exception ignored) {}
                }
            });
        } catch (Exception ignored) {}
    }

    private Runnable withUpdateUiReset(final Runnable next) {
        if (next == null) return null;
        return new Runnable() {
            @Override public void run() {
                resetUpdateUiJs();
                next.run();
            }
        };
    }

boolean sendUpdateUi(final JSONObject event, final Runnable fallback) {
        if (event == null || webView == null || !pageLoaded || isFinishing() || isDestroyed()) return false;
        final String script = "(typeof window.__onUpdateEvent === 'function' && window.__onUpdateEvent(" + event.toString() + ") === true)";
        try {
            runOnUiThread(new Runnable() {
                @Override
                public void run() {
                    try {
                        if (webView == null) {
                            if (fallback != null) withUpdateUiReset(fallback).run();
                            return;
                        }
                        webView.evaluateJavascript(script, new ValueCallback<String>() {
                            @Override
                            public void onReceiveValue(String value) {
                                if (!"true".equals(value) && fallback != null && !isFinishing() && !isDestroyed()) {
                                    try { withUpdateUiReset(fallback).run(); } catch (Exception ignored) {}
                                }
                            }
                        });
                    } catch (Exception e) {
                        if (fallback != null && !isFinishing() && !isDestroyed()) {
                            try { withUpdateUiReset(fallback).run(); } catch (Exception ignored) {}
                        }
                    }
                }
            });
            return true;
        } catch (Exception e) {
            return false;
        }
    }

    private void dispatchUpdateEvent(final JSONObject event, final Runnable nativeFallback) {
        try {
            boolean posted = sendUpdateUi(event, nativeFallback);
            if (!posted && nativeFallback != null && !isFinishing() && !isDestroyed()) withUpdateUiReset(nativeFallback).run();
        } catch (Exception ignored) {}
    }

    private String updateSourceLabel(List<String> urls, int index) {
        if (urls == null || index < 0 || index >= urls.size()) return "更新线路";
        try {
            String url = urls.get(index);
            if (url != null && url.startsWith("https://github.com/")) return "GitHub 官方线路";
            String host = Uri.parse(url).getHost();
            if (host != null && !host.isEmpty()) return "镜像 " + host;
        } catch (Exception ignored) {}
        return "镜像线路";
    }

    private int apkSignatureFlags() {
        if (Build.VERSION.SDK_INT >= 28) {
            return PackageManager.GET_SIGNING_CERTIFICATES | PackageManager.GET_SIGNATURES;
        }
        return PackageManager.GET_SIGNATURES;
    }

    private HashSet<String> signerSet(PackageInfo info) {
        HashSet<String> out = new HashSet<String>();
        if (info == null) return out;
        if (Build.VERSION.SDK_INT >= 28) {
            try {
                if (info.signingInfo != null) {
                    Signature[] signers = info.signingInfo.getApkContentsSigners();
                    if (signers != null) {
                        for (int i = 0; i < signers.length; i++) {
                            if (signers[i] != null) out.add(signers[i].toCharsString());
                        }
                    }
                }
            } catch (Exception ignored) {}
        }
        if (out.isEmpty() && info.signatures != null) {
            for (int i = 0; i < info.signatures.length; i++) {
                if (info.signatures[i] != null) out.add(info.signatures[i].toCharsString());
            }
        }
        return out;
    }

    private boolean hasTrustedSignature(PackageInfo archive) {
        try {
            PackageInfo current = getPackageManager().getPackageInfo(getPackageName(), apkSignatureFlags());
            HashSet<String> wanted = signerSet(current);
            HashSet<String> got = signerSet(archive);
            return !wanted.isEmpty() && wanted.equals(got);
        } catch (Exception e) {
            return false;
        }
    }

    private int updateTargetVersion() {
        if (pendingDownloadTargetVersion > 0) return pendingDownloadTargetVersion;
        try {
            return getSharedPreferences("qiantidu_update", MODE_PRIVATE).getInt("pending_target_version", 0);
        } catch (Exception e) {
            return 0;
        }
    }

    private static JSONObject bestMirrorResult(List<JSONObject> list) {
        JSONObject best = null;
        synchronized (list) {
            for (JSONObject o : list) {
                if (o != null && (best == null || o.optInt("versionCode", 0) > best.optInt("versionCode", 0))) best = o;
            }
        }
        return best;
    }

    private void checkForUpdate(final boolean manual) {
        if (updateDownloading) {
            if (manual) {
                JSONObject ev = new JSONObject();
                try {
                    ev.put("kind", "info");
                    ev.put("title", "正在更新");
                    ev.put("message", "更新正在后台下载，完成后会提示安装。");
                    ev.put("retry", false);
                } catch (Exception ignored) {}
                dispatchUpdateEvent(ev, new Runnable() {
                    @Override public void run() {
                        Toast.makeText(MainActivity.this, "更新正在后台下载，完成后会提示安装", Toast.LENGTH_SHORT).show();
                    }
                });
            }
            return;
        }
        if (updateChecking) {
            if (manual) {
                manualCheckPending = true;
            }
            return;
        }
        final String base = updateBaseUrl();
        if (base.isEmpty()) {
            if (manual) showUpdateInfoDialog("检查更新", "当前安装包不是从 GitHub Actions 构建，暂时不能自动更新。");
            return;
        }
        // 检查中状态由页面内提示展示，避免结果弹窗弹出后原生 Toast 仍停留数秒
        updateChecking = true;
        if (manual) {
            try {
                runOnUiThread(new Runnable() {
                    @Override public void run() {
                        try { if (webView != null) webView.evaluateJavascript("(window.__showUpdateChecking && window.__showUpdateChecking());", null); } catch (Exception ignored) {}
                    }
                });
            } catch (Exception ignored) {}
        }
        final List<String> urls = updateCheckUrls(isUpdateMirrorEnabled());
        new Thread(new Runnable() {
            @Override
            public void run() {
                final AtomicReference<JSONObject> officialResult = new AtomicReference<JSONObject>(null);
                final List<JSONObject> mirrorResults = java.util.Collections.synchronizedList(new ArrayList<JSONObject>());
                final AtomicInteger invalidCount = new AtomicInteger(0);
                final CountDownLatch officialDone = new CountDownLatch(1);
                final CountDownLatch allTasksDone = new CountDownLatch(urls.size());
                final List<Call> inflight = java.util.Collections.synchronizedList(new ArrayList<Call>());
                final AtomicBoolean finished = new AtomicBoolean(false);
                final Object monitor = new Object();
                ExecutorService pool = null;
                try {
                    pool = Executors.newFixedThreadPool(Math.max(1, urls.size()));
                    for (int i = 0; i < urls.size(); i++) {
                        final String url = urls.get(i);
                        final boolean isOfficial = url.startsWith("https://github.com/");
                        pool.execute(new Runnable() {
                            @Override
                            public void run() {
                                try {
                                    if (finished.get()) return;
                                    Request req = new Request.Builder()
                                            .url(url)
                                            .header("User-Agent", "Qiantidu/" + BuildConfig.VERSION_NAME)
                                            .header("Cache-Control", "no-cache")
                                            .build();
                                    Call call = UPDATE_CHECK_CLIENT.newCall(req);
                                    inflight.add(call);
                                    if (finished.get()) { try { call.cancel(); } catch (Throwable ignored) {} return; }
                                    try (Response resp = call.execute()) {
                                        if (!resp.isSuccessful() || resp.body() == null) return;
                                        JSONObject parsed = new JSONObject(resp.body().string());
                                        int vc = parsed.optInt("versionCode", 0);
                                        // Reject absurd/forged versionCodes so an evil mirror cannot cause update DoS.
                                        if (vc <= 0 || vc > BuildConfig.VERSION_CODE + 2000) {
                                            invalidCount.incrementAndGet();
                                            return;
                                        }
                                        if (isOfficial) officialResult.compareAndSet(null, parsed);
                                        else mirrorResults.add(parsed);
                                    }
                                } catch (Throwable ignored) {
                                } finally {
                                    if (isOfficial) officialDone.countDown();
                                    allTasksDone.countDown();
                                    synchronized (monitor) { monitor.notifyAll(); }
                                }
                            }
                        });
                    }
                    try {
                        synchronized (monitor) {
                            long startMs = System.currentTimeMillis();
                            long deadline = startMs + 12000L;
                            long officialGraceEnd = startMs + 3000L;
                            while (true) {
                                long now = System.currentTimeMillis();
                                if (officialResult.get() != null) break; // official valid result wins immediately
                                if (now >= deadline) break;             // overall time budget exhausted
                                boolean officialDoneNow = officialDone.getCount() == 0L;
                                boolean hasMirror = !mirrorResults.isEmpty();
                                if (officialDoneNow && allTasksDone.getCount() == 0L) break; // all lines failed: return immediately
                                if (now >= officialGraceEnd && hasMirror) break; // official too slow, take mirror
                                if (officialDoneNow && hasMirror) {
                                    // Official failed fast; brief settle window lets fresher mirror results arrive.
                                    long settleEnd = now + 400L;
                                    while (System.currentTimeMillis() < settleEnd) {
                                        try { monitor.wait(Math.max(1L, settleEnd - System.currentTimeMillis())); }
                                        catch (InterruptedException ie) { Thread.currentThread().interrupt(); break; }
                                    }
                                    break;
                                }
                                long stepMs = officialDoneNow ? 500L : Math.min(500L, Math.max(1L, officialGraceEnd - now));
                                try { monitor.wait(stepMs); }
                                catch (InterruptedException ie) { Thread.currentThread().interrupt(); break; }
                            }
                        }
                    } catch (Throwable ignored) {
                    }
                } catch (Throwable ignored) {
                } finally {
                    finished.set(true);
                    if (pool != null) pool.shutdownNow();
                    synchronized (inflight) {
                        for (Call c : inflight) {
                            try { c.cancel(); } catch (Throwable ignored) {}
                        }
                    }
                }
                final JSONObject off = officialResult.get();
                final boolean fromOfficial = (off != null);
                final JSONObject result = off != null ? off : bestMirrorResult(mirrorResults);
                final boolean invalid = result == null && invalidCount.get() > 0;
                final boolean needNotes = result != null && (manual || manualCheckPending || result.optInt("versionCode", 0) > BuildConfig.VERSION_CODE);
                final JSONObject changelogData = needNotes ? fetchChangelogData(isUpdateMirrorEnabled()) : null;
                runOnUiThread(new Runnable() {
                    @Override
                    public void run() {
                        updateChecking = false;
                        final boolean report = manual || manualCheckPending;
                        manualCheckPending = false;
                        if (isFinishing() || isDestroyed()) return;
                        if (result == null) {
                            if (report) {
                                if (invalid) {
                                    showUpdateInfoDialog("检查更新失败", "更新服务器返回的版本信息无效，请稍后再试。", true, "error");
                                } else {
                                    showUpdateInfoDialog("检查更新失败", "已尝试 GitHub 官方与镜像加速线路，仍无法获取版本信息。\n可切换 Wi-Fi / 流量后重试，或点「浏览器下载」直接获取最新安装包。", true, "error");
                                }
                            }
                            return;
                        }
                        int latestCode = result.optInt("versionCode", 0);
                        if (latestCode <= 0) {
                            if (report) showUpdateInfoDialog("检查更新失败", "更新服务器返回的版本信息无效，请稍后再试。", true, "error");
                            return;
                        }
                        String latestName = result.optString("versionName", "").trim();
                        if (latestName.isEmpty() || !latestName.matches("\\d+\\.\\d+\\.\\d+([._-][A-Za-z0-9]+)?")) latestName = "1.0." + latestCode;
                        if (latestCode <= BuildConfig.VERSION_CODE) {
                            if (report) {
                                String latestNotes = pickChangelogNotes(changelogData, BuildConfig.VERSION_CODE, BuildConfig.VERSION_NAME);
                                showUpdateInfoDialog("当前已是最新版本", "当前版本：" + BuildConfig.VERSION_NAME + "\n不需要更新。", false, "latest", latestNotes);
                            }
                            return;
                        }
                        SharedPreferences prefs = getSharedPreferences("qiantidu_update", MODE_PRIVATE);
                        if (!report && prefs.getInt("skipped_version", -1) == latestCode) return;
                        String fileNotes = pickChangelogNotes(changelogData, latestCode, latestName);
                        String rawNotes = result.optString("notes", "").trim();
                        String baseNotes = !fileNotes.isEmpty() ? fileNotes : rawNotes;
                        String mirrorTip = "版本信息来自镜像加速线路（安装包仍会严格校验官方签名与包名）。";
                        String safeNotes = fromOfficial ? baseNotes : (baseNotes.isEmpty() ? mirrorTip : baseNotes + "\n\n" + mirrorTip);
                        showUpdateDialog(latestCode, latestName, safeNotes, result.optLong("size", 0L));
                    }
                });
            }
        }, "qiantidu-update-check").start();
    }

    private void showUpdateDialog(final int latestCode, final String latestName, String notes, long size) {
        if (isFinishing() || isDestroyed()) return;
        final long packageSize = Math.max(0L, size);
        try {
            getSharedPreferences("qiantidu_update", MODE_PRIVATE).edit()
                    .putString("pending_version_name", latestName == null ? "" : latestName)
                    .putLong("pending_apk_size", packageSize)
                    .apply();
        } catch (Exception ignored) {}
        String n = notes == null ? "" : notes.trim();
        if (n.length() > 3200) n = n.substring(0, 3200) + "…";
        JSONObject ev = new JSONObject();
        try {
            ev.put("kind", "available");
            ev.put("versionCode", latestCode);
            ev.put("versionName", latestName == null ? "" : latestName);
            ev.put("notes", n);
            ev.put("currentVersion", BuildConfig.VERSION_NAME);
            ev.put("mirror", isUpdateMirrorEnabled());
            ev.put("size", packageSize);
        } catch (Exception ignored) {}
        final String notesFinal = n;
        dispatchUpdateEvent(ev, new Runnable() {
            @Override public void run() { showNativeUpdateDialog(latestCode, latestName, notesFinal); }
        });
    }

    private void showNativeUpdateDialog(final int latestCode, final String latestName, String n) {
        if (isFinishing() || isDestroyed()) return;
        if (updateInfoDialog != null) { try { updateInfoDialog.dismiss(); } catch (Exception ignored) {} updateInfoDialog = null; }
        if (updateDialog != null) {
            try { updateDialog.dismiss(); } catch (Exception ignored) {}
            updateDialog = null;
        }
        StringBuilder msg = new StringBuilder();
        msg.append("当前版本：").append(BuildConfig.VERSION_NAME).append("\n");
        msg.append("最新版本：").append(latestName).append("\n\n");
        if (!n.isEmpty()) msg.append(n).append("\n\n");
        msg.append("下载线路：").append(isUpdateMirrorEnabled() ? "镜像加速（失败会自动切回 GitHub 官方）" : "GitHub 官方").append("\n");
        msg.append("下载完成后会校验安装包版本和签名，校验不通过不会安装。\n");
        msg.append("下载会在后台进行，期间可以继续使用 App；完成后会提示安装。\n题库、做题记录和 API Key 不会丢失。");
        updateDialog = new AlertDialog.Builder(this)
                .setTitle("发现新版本")
                .setMessage(msg.toString())
                .setPositiveButton("更新", (dialog, which) -> downloadUpdate(latestCode))
                .setNegativeButton("暂不更新", (dialog, which) ->
                        getSharedPreferences("qiantidu_update", MODE_PRIVATE).edit()
                                .putInt("skipped_version", latestCode).apply())
                .create();
        updateDialog.show();
    }

    private void showUpdateInfoDialog(String title, String message) {
        showUpdateInfoDialog(title, message, false, "info");
    }

    private void showUpdateInfoDialog(String title, String message, boolean retry, String kind) {
        showUpdateInfoDialog(title, message, retry, kind, "");
    }

    private void showUpdateInfoDialog(String title, String message, boolean retry, String kind, String notes) {
        JSONObject ev = new JSONObject();
        String noteText = notes == null ? "" : notes.trim();
        try {
            ev.put("kind", kind == null ? "info" : kind);
            ev.put("title", title == null ? "" : title);
            ev.put("message", message == null ? "" : message);
            ev.put("retry", retry);
            ev.put("currentVersion", BuildConfig.VERSION_NAME);
            if (!noteText.isEmpty()) ev.put("notes", noteText);
        } catch (Exception ignored) {}
        final String tFinal = title == null ? "更新提示" : title;
        final String mFinal = (message == null ? "" : message) + (!noteText.isEmpty() && "latest".equals(kind) ? "\n\n版本更新内容：\n" + noteText : "");
        final boolean retryFinal = retry;
        dispatchUpdateEvent(ev, new Runnable() {
            @Override public void run() { showNativeUpdateInfoDialog(tFinal, mFinal, retryFinal); }
        });
    }

    private void showNativeUpdateInfoDialog(String title, String message, boolean retry) {
        if (isFinishing() || isDestroyed()) return;
        if (updateInfoDialog != null) { try { updateInfoDialog.dismiss(); } catch (Exception ignored) {} updateInfoDialog = null; }
        AlertDialog.Builder builder = new AlertDialog.Builder(this)
                .setTitle(title)
                .setMessage(message)
                .setPositiveButton("知道了", null);
        if (retry) builder.setNegativeButton("重试", (dialog, which) -> checkForUpdate(true));
        final AlertDialog dialog = builder.create();
        dialog.setOnDismissListener(d -> {
            if (updateInfoDialog == dialog) updateInfoDialog = null;
        });
        updateInfoDialog = dialog;
        dialog.show();
    }

    private void startUpdateProgressService(long downloadId) {
        if (downloadId <= 0L) return;
        try {
            Intent intent = new Intent(this, UpdateService.class);
            intent.putExtra(UpdateService.EXTRA_DOWNLOAD_ID, downloadId);
            startForegroundService(intent);
        } catch (Exception ignored) {
            // The download itself still continues via DownloadManager.
        }
    }

    private void stopUpdateProgressService() {
        try { stopService(new Intent(this, UpdateService.class)); } catch (Exception ignored) {}
        try {
            NotificationManager nm = (NotificationManager) getSystemService(NOTIFICATION_SERVICE);
            if (nm != null) nm.cancel(UpdateService.NOTIFICATION_ID);
        } catch (Exception ignored) {}
    }

    private DownloadManager updateDownloadManager() {
        if (downloadManager == null) {
            try { downloadManager = (DownloadManager) getSystemService(DOWNLOAD_SERVICE); } catch (Exception ignored) {}
        }
        return downloadManager;
    }

    static File updateApkFileFor(Context ctx) {
        try {
            File dir = ctx.getExternalFilesDir(Environment.DIRECTORY_DOWNLOADS);
            if (dir == null) return null;
            if (!dir.exists()) dir.mkdirs();
            return new File(dir, "qiantidu.apk");
        } catch (Exception e) {
            return null;
        }
    }

    private File updateApkFile() {
        return updateApkFileFor(this);
    }

    private void cleanupLegacyUpdateCache() {
        try {
            File old = new File(new File(getCacheDir(), "updates"), "qiantidu.apk");
            if (old.exists()) old.delete();
        } catch (Exception ignored) {}
    }

    private void removeLastUpdateDownloadRecord() {
        try {
            SharedPreferences prefs = getSharedPreferences("qiantidu_update", MODE_PRIVATE);
            long id = prefs.getLong("last_download_id", -1L);
            if (id > 0) {
                DownloadManager dm = updateDownloadManager();
                if (dm != null) {
                    try { dm.remove(id); } catch (Exception ignored) {}
                }
            }
            prefs.edit().remove("last_download_id").remove("pending_download_id").apply();
        } catch (Exception ignored) {}
    }

    private void cleanupOldUpdateApk() {
        cleanupLegacyUpdateCache();
        try {
            File apk = updateApkFile();
            if (apk == null || !apk.exists()) {
                removeLastUpdateDownloadRecord();
                return;
            }
            PackageInfo info = null;
            try { info = getPackageManager().getPackageArchiveInfo(apk.getAbsolutePath(), 0); } catch (Exception ignored) {}
            if (info == null || !getPackageName().equals(info.packageName)) {
                try { apk.delete(); } catch (Exception ignored) {}
                removeLastUpdateDownloadRecord();
                return;
            }
            long version = Build.VERSION.SDK_INT >= 28 ? info.getLongVersionCode() : info.versionCode;
            if (version <= BuildConfig.VERSION_CODE) {
                try { apk.delete(); } catch (Exception ignored) {}
                removeLastUpdateDownloadRecord();
            }
        } catch (Exception ignored) {}
    }

    private void downloadUpdate(final int targetVersionCode) {
        pendingDownloadTargetVersion = targetVersionCode;
        if (updateDownloading) {
            Toast.makeText(this, "更新正在后台下载，完成后会提示安装", Toast.LENGTH_SHORT).show();
            return;
        }
        if (Build.VERSION.SDK_INT >= 33
                && checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) {
            if (!pendingDownloadAfterPermission) {
                pendingDownloadAfterPermission = true;
                try {
                    requestPermissions(new String[]{Manifest.permission.POST_NOTIFICATIONS}, REQUEST_NOTIFY);
                } catch (Exception e) {
                    pendingDownloadAfterPermission = false;
                    startBackgroundUpdateDownload();
                }
            }
            return;
        }
        if (Build.VERSION.SDK_INT < 33) {
            try {
                NotificationManager nm = (NotificationManager) getSystemService(NOTIFICATION_SERVICE);
                if (nm != null && !nm.areNotificationsEnabled()) {
                    Toast.makeText(this, "未开启通知权限：后台下载时通知栏不会显示进度，但下载会继续。", Toast.LENGTH_LONG).show();
                }
            } catch (Exception ignored) {}
        }
        startBackgroundUpdateDownload();
    }

    private void startBackgroundUpdateDownload() {
        if (updateDownloading) {
            Toast.makeText(this, "更新正在后台下载，完成后会提示安装", Toast.LENGTH_SHORT).show();
            return;
        }
        final boolean mirror = isUpdateMirrorEnabled();
        final List<String> list = updateDownloadUrls(mirror);
        if (list.isEmpty()) {
            showUpdateInfoDialog("更新失败", "没有可用的更新地址。");
            return;
        }
        final ArrayList<String> urls = new ArrayList<String>(list);
        final int target = pendingDownloadTargetVersion;
        // Cancel any old system DownloadManager task and its record. New updates are
        // downloaded by the app itself so the HarmonyOS system download manager is
        // no longer involved.
        removeLastUpdateDownloadRecord();
        cancelUpdateStallWatchdog();
        try {
            File old = updateApkFile();
            if (old != null && old.exists()) old.delete();
        } catch (Exception ignored) {}
        try {
            SharedPreferences updatePrefs = getSharedPreferences("qiantidu_update", MODE_PRIVATE);
            long knownSize = updatePrefs.getLong("pending_apk_size", 0L);
            updatePrefs.edit()
                    .putString("pending_mode", "internal")
                    .putString("pending_download_state", "preparing")
                    .putLong("pending_downloaded_bytes", 0L)
                    .putString("pending_download_error", "")
                    .putBoolean("pending_mirror", mirror)
                    .putInt("pending_source_index", 0)
                    .putInt("pending_target_version", target)
                    .putLong("pending_total_bytes", knownSize > 0L ? knownSize : 0L)
                    .commit();
        } catch (Exception ignored) {}
        UpdateService.INTERNAL_ACTIVE = true;
        updateDownloading = true;
        Intent svc = new Intent(this, UpdateService.class);
        svc.putExtra(UpdateService.EXTRA_INTERNAL, true);
        svc.putStringArrayListExtra(UpdateService.EXTRA_URLS, urls);
        try {
            startForegroundService(svc);
            Toast.makeText(this, "开始 App 内下载更新，完成后会提示安装", Toast.LENGTH_SHORT).show();
        } catch (Exception e) {
            UpdateService.INTERNAL_ACTIVE = false;
            updateDownloading = false;
            failInternalUpdate("更新失败", "无法启动 App 内下载：" + (e.getMessage() == null ? "未知错误" : e.getMessage()));
        }
    }

    private void enqueueUpdateDownload(final int sourceIndex, final List<String> urls, final int targetVersionCode) {
        if (urls == null || sourceIndex < 0 || sourceIndex >= urls.size()) {
            updateDownloading = false;
            showUpdateInfoDialog("更新失败", "没有可用的下载线路。");
            return;
        }
        final File apk = updateApkFile();
        if (apk == null) {
            updateDownloading = false;
            showUpdateInfoDialog("更新失败", "无法创建下载目录。");
            return;
        }
        final DownloadManager dm = updateDownloadManager();
        if (dm == null) {
            updateDownloading = false;
            showUpdateInfoDialog("更新失败", "系统下载服务不可用。");
            return;
        }
        pendingDownloadTargetVersion = targetVersionCode;
        try {
            if (apk.exists()) apk.delete();
            final boolean official = urls.get(sourceIndex).startsWith("https://github.com/");
            // The progress notification is posted by our own UpdateService. Keep the
            // DownloadManager notification hidden so there is only one progress bar and
            // the system cannot offer an unverified install entry on completion.
            DownloadManager.Request request = new DownloadManager.Request(Uri.parse(urls.get(sourceIndex)))
                    .setTitle("千题渡更新")
                    .setDescription(official ? "正在后台下载新版本（官方线路）" : "正在后台下载新版本（镜像加速）")
                    .setMimeType("application/vnd.android.package-archive")
                    .setNotificationVisibility(DownloadManager.Request.VISIBILITY_HIDDEN)
                    .setDestinationInExternalFilesDir(this, Environment.DIRECTORY_DOWNLOADS, "qiantidu.apk")
                    .setAllowedOverMetered(true)
                    .setAllowedOverRoaming(false);
            long id = dm.enqueue(request);
            if (id <= 0) throw new Exception("系统没有创建下载任务");
            updateDownloadId = id;
            updateDownloading = true;
            getSharedPreferences("qiantidu_update", MODE_PRIVATE).edit()
                    .putLong("pending_download_id", id)
                    .putLong("last_download_id", id)
                    .putInt("pending_source_index", sourceIndex)
                    .putInt("pending_target_version", targetVersionCode)
                    .commit();
            startUpdateProgressService(id);
            startUpdateStallWatchdog(id);
            try {
                final SharedPreferences probePrefs = getSharedPreferences("qiantidu_update", MODE_PRIVATE);
                if (probePrefs.getLong("pending_total_bytes", 0L) <= 0L) {
                    final long probeId = id;
                    final String probeUrl = urls.get(sourceIndex);
                    new Thread(new Runnable() {
                        @Override
                        public void run() {
                            try {
                                long probed = probeUpdateSize(probeUrl);
                                if (probed > 0L) {
                                    SharedPreferences p = getSharedPreferences("qiantidu_update", MODE_PRIVATE);
                                    if (p.getLong("pending_download_id", -1L) == probeId) {
                                        p.edit().putLong("pending_total_bytes", probed).apply();
                                    }
                                }
                            } catch (Exception ignored) {}
                        }
                    }).start();
                }
            } catch (Exception ignored) {}
            if (sourceIndex == 0) {
                Toast.makeText(this, "更新已转入后台下载（" + updateSourceLabel(urls, sourceIndex) + "），完成后会提示安装。", Toast.LENGTH_LONG).show();
            }
        } catch (Exception e) {
            updateDownloading = false;
            String em = e.getMessage() == null ? "未知错误" : e.getMessage();
            showUpdateInfoDialog("更新失败", "无法开始后台下载：" + em);
        }
    }

    private void cleanupCompletedUpdate() {
        pendingDownloadTargetVersion = 0;
        UpdateService.INTERNAL_ACTIVE = false;
        stopUpdateProgressService();
        try {
            File apk = updateApkFile();
            if (apk != null) apk.delete();
        } catch (Exception ignored) {}
        removeLastUpdateDownloadRecord();
        try {
            getSharedPreferences("qiantidu_update", MODE_PRIVATE).edit()
                    .remove("pending_download_id")
                    .remove("pending_source_index")
                    .remove("pending_target_version")
                    .remove("pending_mirror")
                    .remove("pending_total_bytes")
                    .remove("pending_apk_size")
                    .remove("pending_version_name")
                    .remove("pending_mode")
                    .remove("pending_download_state")
                    .remove("pending_downloaded_bytes")
                    .remove("pending_download_error")
                    .apply();
        } catch (Exception ignored) {}
    }

    /**
     * Drop a pending update whose target version is already installed. This is
     * the common case after the user installs a newer APK while an older
     * DownloadManager task is still sitting in "waiting/running" at 0 bytes;
     * without this cleanup the old "正在下载更新" state survives every launch.
     */
    private void cleanupStaleUpdateDownload(long id) {
        updateDownloading = false;
        updateDownloadId = -1L;
        pendingDownloadTargetVersion = 0;
        cancelUpdateStallWatchdog();
        try {
            DownloadManager dm = updateDownloadManager();
            if (dm != null && id > 0L) {
                try { dm.remove(id); } catch (Exception ignored) {}
            }
        } catch (Exception ignored) {}
        stopUpdateProgressService();
        cleanupCompletedUpdate();
        try {
            getSharedPreferences("qiantidu_update", MODE_PRIVATE).edit()
                    .remove("pending_download_id")
                    .remove("pending_version_name")
                    .apply();
        } catch (Exception ignored) {}
    }

    private boolean tryNextUpdateSource() {
        try {
            SharedPreferences prefs = getSharedPreferences("qiantidu_update", MODE_PRIVATE);
            int currentIndex = prefs.getInt("pending_source_index", 0);
            boolean mirror = prefs.getBoolean("pending_mirror", false);
            int target = updateTargetVersion();
            List<String> urls = updateDownloadUrls(mirror);
            int next = currentIndex + 1;
            if (next >= urls.size()) return false;
            updateDownloading = false;
            Toast.makeText(this, "当前下载线路失败，正在自动切换：" + updateSourceLabel(urls, next), Toast.LENGTH_SHORT).show();
            enqueueUpdateDownload(next, urls, target);
            return true;
        } catch (Exception e) {
            return false;
        }
    }

    private void failUpdateAttempt(String title, String message) {
        try {
            File apk = updateApkFile();
            if (apk != null) apk.delete();
        } catch (Exception ignored) {}
        cancelUpdateStallWatchdog();
        removeLastUpdateDownloadRecord();
        updateDownloading = false;
        if (tryNextUpdateSource()) return;
        String finalMessage = message;
        finalMessage += "\n已尝试 GitHub 官方线路和镜像线路。";
        showUpdateInfoDialog(title, finalMessage);
    }

    private final Runnable updateStallWatchdog = new Runnable() {
        @Override
        public void run() {
            try {
                long id = watchDownloadId;
                if (id <= 0L || !updateDownloading || root == null) return;
                DownloadManager dm = updateDownloadManager();
                if (dm == null) return;
                int status = -1;
                long downloaded = 0L;
                Cursor c = null;
                try {
                    c = dm.query(new DownloadManager.Query().setFilterById(id));
                    if (c != null && c.moveToFirst()) {
                        status = c.getInt(c.getColumnIndex(DownloadManager.COLUMN_STATUS));
                        downloaded = c.getLong(c.getColumnIndex(DownloadManager.COLUMN_BYTES_DOWNLOADED_SO_FAR));
                    }
                } finally {
                    if (c != null) { try { c.close(); } catch (Exception ignored) {} }
                }
                if (status == DownloadManager.STATUS_SUCCESSFUL || status == DownloadManager.STATUS_FAILED) {
                    // The download-complete receiver (or the next onResume) takes over.
                    return;
                }
                long now = SystemClock.elapsedRealtime();
                if (downloaded > watchLastBytes) {
                    watchLastBytes = downloaded;
                    watchLastProgressAt = now;
                }
                if (status == DownloadManager.STATUS_PENDING
                        || status == DownloadManager.STATUS_RUNNING
                        || status == DownloadManager.STATUS_PAUSED) {
                    if (watchLastProgressAt <= 0L) watchLastProgressAt = now;
                    if (now - watchLastProgressAt >= UPDATE_STALL_TIMEOUT_MS) {
                        int target = updateTargetVersion();
                        if (target > 0 && target <= BuildConfig.VERSION_CODE) {
                            cleanupStaleUpdateDownload(id);
                        } else {
                            // Cancel the stuck system task, then let the normal
                            // failure path switch to the next mirror / show an error.
                            updateDownloading = false;
                            try { dm.remove(id); } catch (Exception ignored) {}
                            watchDownloadId = -1L;
                            failUpdateAttempt("更新下载超时", "后台下载长时间没有进度，已取消这次下载。");
                        }
                        return;
                    }
                }
                root.postDelayed(this, 2500L);
            } catch (Throwable ignored) {
                try { if (root != null) root.postDelayed(this, 4000L); } catch (Throwable ignored2) {}
            }
        }
    };

    private void startUpdateStallWatchdog(long id) {
        cancelUpdateStallWatchdog();
        if (id <= 0L || root == null) return;
        try {
            watchDownloadId = id;
            watchLastBytes = -1L;
            watchLastProgressAt = SystemClock.elapsedRealtime();
            root.postDelayed(updateStallWatchdog, 2500L);
        } catch (Throwable ignored) {}
    }

    private void cancelUpdateStallWatchdog() {
        try { if (root != null) root.removeCallbacks(updateStallWatchdog); } catch (Throwable ignored) {}
        watchDownloadId = -1L;
        watchLastBytes = -1L;
        watchLastProgressAt = 0L;
    }

    private void registerUpdateDownloadReceiver() {
        if (updateDownloadReceiverRegistered) return;
        try {
            if (updateDownloadReceiver == null) {
                updateDownloadReceiver = new BroadcastReceiver() {
                    @Override
                    public void onReceive(Context context, Intent intent) {
                        if (intent == null) return;
                        String action = intent.getAction();
                        if (UpdateService.ACTION_UPDATE_DONE.equals(action)) {
                            handleInternalUpdateDownloadFinished();
                            return;
                        }
                        if (!DownloadManager.ACTION_DOWNLOAD_COMPLETE.equals(action)) return;
                        long id = intent.getLongExtra(DownloadManager.EXTRA_DOWNLOAD_ID, -1L);
                        long pending = getSharedPreferences("qiantidu_update", MODE_PRIVATE).getLong("pending_download_id", -1L);
                        if (id > 0 && (id == pending || id == updateDownloadId)) {
                            handleUpdateDownloadFinished();
                        }
                    }
                };
            }
            IntentFilter filter = new IntentFilter(DownloadManager.ACTION_DOWNLOAD_COMPLETE);
            filter.addAction(UpdateService.ACTION_UPDATE_DONE);
            if (Build.VERSION.SDK_INT >= 33) {
                registerReceiver(updateDownloadReceiver, filter, Context.RECEIVER_NOT_EXPORTED);
            } else {
                registerReceiver(updateDownloadReceiver, filter);
            }
            updateDownloadReceiverRegistered = true;
        } catch (Exception ignored) {}
    }

    private void unregisterUpdateDownloadReceiver() {
        if (!updateDownloadReceiverRegistered || updateDownloadReceiver == null) return;
        try { unregisterReceiver(updateDownloadReceiver); } catch (Exception ignored) {}
        updateDownloadReceiverRegistered = false;
    }

    private void resumePendingUpdateDownload() {
        try {
            SharedPreferences prefs = getSharedPreferences("qiantidu_update", MODE_PRIVATE);
            if ("internal".equals(prefs.getString("pending_mode", ""))) {
                int internalTarget = prefs.getInt("pending_target_version", 0);
                if (internalTarget > 0 && internalTarget <= BuildConfig.VERSION_CODE) {
                    cleanupStaleUpdateDownload(-1L);
                    return;
                }
                String internalState = prefs.getString("pending_download_state", "");
                if ("successful".equals(internalState) || "failed".equals(internalState)) {
                    handleInternalUpdateDownloadFinished();
                    return;
                }
                if ("preparing".equals(internalState) || "running".equals(internalState)) {
                    if (!UpdateService.INTERNAL_ACTIVE) {
                        failInternalUpdate("更新下载中断", "后台下载没有继续，请重试。");
                        return;
                    }
                    updateDownloading = true;
                    pendingDownloadTargetVersion = internalTarget;
                    return;
                }
                cleanupCompletedUpdate();
                return;
            }
            long id = prefs.getLong("pending_download_id", -1L);
            if (id <= 0) id = updateDownloadId;
            if (id <= 0) {
                stopUpdateProgressService();
                if (!updateDownloading) cleanupOldUpdateApk();
                return;
            }
            int target = prefs.getInt("pending_target_version", 0);
            if (target > 0 && target <= BuildConfig.VERSION_CODE) {
                cleanupStaleUpdateDownload(id);
                return;
            }
            updateDownloadId = id;
            handleUpdateDownloadFinished();
        } catch (Exception ignored) {}
    }

    private void handleUpdateDownloadFinished() {
        long id = updateDownloadId;
        try {
            SharedPreferences prefs = getSharedPreferences("qiantidu_update", MODE_PRIVATE);
            long pending = prefs.getLong("pending_download_id", -1L);
            if (pending > 0) id = pending;
            if (id <= 0) { updateDownloading = false; return; }
            DownloadManager dm = updateDownloadManager();
            if (dm == null) { updateDownloading = false; return; }
            int pendingTarget = updateTargetVersion();
            if (pendingTarget > 0 && pendingTarget <= BuildConfig.VERSION_CODE) {
                cleanupStaleUpdateDownload(id);
                return;
            }
            int status = -1;
            int reason = 0;
            Cursor c = null;
            try {
                c = dm.query(new DownloadManager.Query().setFilterById(id));
                if (c != null && c.moveToFirst()) {
                    status = c.getInt(c.getColumnIndex(DownloadManager.COLUMN_STATUS));
                    reason = c.getInt(c.getColumnIndex(DownloadManager.COLUMN_REASON));
                }
            } finally {
                if (c != null) { try { c.close(); } catch (Exception ignored) {} }
            }
            if (status == DownloadManager.STATUS_PENDING
                    || status == DownloadManager.STATUS_RUNNING
                    || status == DownloadManager.STATUS_PAUSED) {
                updateDownloading = true;
                startUpdateStallWatchdog(id);
                return;
            }
            updateDownloading = false;
            updateDownloadId = -1L;
            cancelUpdateStallWatchdog();
            prefs.edit().remove("pending_download_id").apply();
            stopUpdateProgressService();
            final int target = updateTargetVersion();
            final boolean alreadyInstalled = target > 0 && target <= BuildConfig.VERSION_CODE;
            if (status == DownloadManager.STATUS_SUCCESSFUL) {
                if (alreadyInstalled) {
                    cleanupCompletedUpdate();
                    return;
                }
                File apk = updateApkFile();
                if (apk == null || !apk.exists() || apk.length() == 0) {
                    failUpdateAttempt("更新失败", "更新文件不完整，请重试。");
                    return;
                }
                PackageInfo info = null;
                try {
                    info = getPackageManager().getPackageArchiveInfo(apk.getAbsolutePath(), apkSignatureFlags());
                } catch (Exception ignored) {}
                if (info == null || !getPackageName().equals(info.packageName)) {
                    failUpdateAttempt("更新失败", "下载的文件不是有效的安装包，请重试。");
                    return;
                }
                if (!hasTrustedSignature(info)) {
                    failUpdateAttempt("更新失败", "下载的安装包签名校验失败，已拒绝安装。\n请只从官方 GitHub Release 或本 App 内更新；如果刚更换过签名，需要手动重新安装一次。");
                    return;
                }
                long version = Build.VERSION.SDK_INT >= 28 ? info.getLongVersionCode() : info.versionCode;
                if (version <= BuildConfig.VERSION_CODE) {
                    if (target > BuildConfig.VERSION_CODE) {
                        failUpdateAttempt("更新失败", "下载线路提供的安装包版本较旧。");
                    } else {
                        cleanupCompletedUpdate();
                    }
                    return;
                }
                if (target > BuildConfig.VERSION_CODE && version < target) {
                    failUpdateAttempt("更新失败", "下载线路提供的安装包不是最新版。");
                    return;
                }
                Toast.makeText(this, "更新下载完成，正在打开安装", Toast.LENGTH_SHORT).show();
                installApk(apk);
            } else if (status == DownloadManager.STATUS_FAILED) {
                if (alreadyInstalled) {
                    cleanupCompletedUpdate();
                    return;
                }
                failUpdateAttempt("更新下载失败", "后台下载没有成功，请检查网络或存储空间后重试。" + (reason > 0 ? "（原因码 " + reason + "）" : ""));
            }
        } catch (Exception e) {
            updateDownloading = false;
        }
    }

    private void failInternalUpdate(String title, String message) {
        updateDownloading = false;
        updateDownloadId = -1L;
        pendingDownloadTargetVersion = 0;
        cancelUpdateStallWatchdog();
        UpdateService.INTERNAL_ACTIVE = false;
        try {
            File apk = updateApkFile();
            if (apk != null) apk.delete();
        } catch (Exception ignored) {}
        try {
            getSharedPreferences("qiantidu_update", MODE_PRIVATE).edit()
                    .remove("pending_mode")
                    .remove("pending_download_state")
                    .remove("pending_downloaded_bytes")
                    .remove("pending_download_error")
                    .remove("pending_target_version")
                    .remove("pending_version_name")
                    .remove("pending_total_bytes")
                    .remove("pending_apk_size")
                    .remove("pending_source_index")
                    .remove("pending_mirror")
                    .remove("pending_download_id")
                    .remove("last_download_id")
                    .apply();
        } catch (Exception ignored) {}
        try { stopUpdateProgressService(); } catch (Exception ignored) {}
        showUpdateInfoDialog(title == null ? "更新下载失败" : title, message == null ? "" : message, true, "error");
    }

    private void handleInternalUpdateDownloadFinished() {
        try {
            SharedPreferences prefs = getSharedPreferences("qiantidu_update", MODE_PRIVATE);
            String state = prefs.getString("pending_download_state", "");
            int target = prefs.getInt("pending_target_version", 0);
            if (target > 0 && target <= BuildConfig.VERSION_CODE) {
                cleanupStaleUpdateDownload(-1L);
                return;
            }
            if ("failed".equals(state)) {
                String err = prefs.getString("pending_download_error", "");
                failInternalUpdate("更新下载失败", "App 内下载没有成功" + (err == null || err.isEmpty() ? "。" : "：" + err) + "\n已尝试 GitHub 官方线路和镜像线路。");
                return;
            }
            if (!"successful".equals(state)) return;
            updateDownloading = false;
            updateDownloadId = -1L;
            pendingDownloadTargetVersion = 0;
            cancelUpdateStallWatchdog();
            UpdateService.INTERNAL_ACTIVE = false;
            prefs.edit()
                    .remove("pending_mode")
                    .remove("pending_download_state")
                    .remove("pending_downloaded_bytes")
                    .remove("pending_download_error")
                    .remove("pending_target_version")
                    .remove("pending_version_name")
                    .remove("pending_total_bytes")
                    .remove("pending_apk_size")
                    .remove("pending_source_index")
                    .remove("pending_mirror")
                    .remove("pending_download_id")
                    .remove("last_download_id")
                    .apply();
            File apk = updateApkFile();
            if (apk == null || !apk.exists() || apk.length() == 0) {
                failInternalUpdate("更新失败", "更新文件不完整，请重试。");
                return;
            }
            PackageInfo info = null;
            try { info = getPackageManager().getPackageArchiveInfo(apk.getAbsolutePath(), apkSignatureFlags()); } catch (Exception ignored) {}
            if (info == null || !getPackageName().equals(info.packageName)) {
                failInternalUpdate("更新失败", "下载的文件不是有效的安装包，请重试。");
                return;
            }
            if (!hasTrustedSignature(info)) {
                failInternalUpdate("更新失败", "下载的安装包签名校验失败，已拒绝安装。\n请只从官方 GitHub Release 或本 App 内更新；如果刚更换过签名，需要手动重新安装一次。");
                return;
            }
            long version = Build.VERSION.SDK_INT >= 28 ? info.getLongVersionCode() : info.versionCode;
            if (version <= BuildConfig.VERSION_CODE) {
                if (target > BuildConfig.VERSION_CODE) {
                    failInternalUpdate("更新失败", "下载线路提供的安装包版本较旧。");
                } else {
                    cleanupCompletedUpdate();
                }
                return;
            }
            if (target > BuildConfig.VERSION_CODE && version < target) {
                failInternalUpdate("更新失败", "下载线路提供的安装包不是最新版。");
                return;
            }
            Toast.makeText(this, "更新下载完成，正在打开安装", Toast.LENGTH_SHORT).show();
            installApk(apk);
        } catch (Exception e) {
            updateDownloading = false;
            UpdateService.INTERNAL_ACTIVE = false;
        }
    }

    private String shareAppMessage() {
        StringBuilder text = new StringBuilder();
        text.append("推荐一个离线刷题 App「千题渡」：\n");
        text.append("导入试卷、错题复习、答题热力图、AI 出卷，数据只保存在本机。\n");
        String repo = BuildConfig.UPDATE_REPO == null ? "" : BuildConfig.UPDATE_REPO.trim();
        if (!repo.isEmpty()) {
            String release = "https://github.com/" + repo + "/releases/latest";
            text.append("发布页：").append(release).append("\n");
            text.append("安装包：").append(release).append("/download/qiantidu.apk");
        }
        return text.toString();
    }

    private void shareAppText() {
        try {
            Intent send = new Intent(Intent.ACTION_SEND);
            send.setType("text/plain");
            send.putExtra(Intent.EXTRA_SUBJECT, "千题渡 App");
            send.putExtra(Intent.EXTRA_TEXT, shareAppMessage());
            startActivity(Intent.createChooser(send, "分享千题渡 App"));
        } catch (Exception e) {
            try { Toast.makeText(this, "没有可以分享的应用。", Toast.LENGTH_SHORT).show(); } catch (Exception ignored) {}
        }
    }

    private void shareApkFile(File apk) throws Exception {
        Uri uri = FileProvider.getUriForFile(this, getPackageName() + ".fileprovider", apk);
        Intent send = new Intent(Intent.ACTION_SEND);
        send.setType("application/vnd.android.package-archive");
        send.putExtra(Intent.EXTRA_STREAM, uri);
        send.putExtra(Intent.EXTRA_SUBJECT, "千题渡 App 安装包");
        send.putExtra(Intent.EXTRA_TEXT, shareAppMessage());
        send.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION);
        send.setClipData(ClipData.newRawUri("qiantidu.apk", uri));
        startActivity(Intent.createChooser(send, "分享千题渡 App"));
    }

    private void shareAppAsync() {
        runOnUiThread(new Runnable() {
            @Override
            public void run() {
                try { Toast.makeText(MainActivity.this, "正在准备安装包…", Toast.LENGTH_SHORT).show(); } catch (Exception ignored) {}
            }
        });
        new Thread(new Runnable() {
            @Override
            public void run() {
                try {
                    File base = new File(getPackageCodePath());
                    if (!base.isFile() || base.length() <= 0L) throw new Exception("安装包文件不可用");
                    File dir = new File(getCacheDir(), "shared");
                    if (!dir.exists() && !dir.mkdirs()) throw new Exception("无法创建分享目录");
                    File apk = new File(dir, "qiantidu.apk");
                    InputStream in = new FileInputStream(base);
                    OutputStream out = new FileOutputStream(apk);
                    try {
                        byte[] buf = new byte[64 * 1024];
                        int n;
                        while ((n = in.read(buf)) > 0) out.write(buf, 0, n);
                        out.flush();
                    } finally {
                        try { in.close(); } catch (Exception ignored) {}
                        try { out.close(); } catch (Exception ignored) {}
                    }
                    final File shared = apk;
                    runOnUiThread(new Runnable() {
                        @Override
                        public void run() {
                            try {
                                shareApkFile(shared);
                            } catch (Exception e) {
                                shareAppText();
                            }
                        }
                    });
                } catch (Exception e) {
                    runOnUiThread(new Runnable() {
                        @Override
                        public void run() {
                            shareAppText();
                        }
                    });
                }
            }
        }, "qiantidu-share-prep").start();
    }

    private void openUpdateInBrowserInternal(boolean mirrorFirst) {
        String repo = BuildConfig.UPDATE_REPO == null ? "" : BuildConfig.UPDATE_REPO.trim();
        if (repo.isEmpty()) {
            Toast.makeText(this, "当前安装包未配置更新仓库。", Toast.LENGTH_LONG).show();
            return;
        }
        String official = "https://github.com/" + repo + "/releases/latest/download/qiantidu.apk";
        String mirrorUrl = UPDATE_MIRROR_PREFIXES[0] + official;
        String first = mirrorFirst ? mirrorUrl : official;
        String second = mirrorFirst ? official : mirrorUrl;
        String[] order = new String[]{ first, second };
        for (int i = 0; i < order.length; i++) {
            try {
                Intent view = new Intent(Intent.ACTION_VIEW, Uri.parse(order[i]));
                view.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
                startActivity(view);
                return;
            } catch (Exception ignored) {
            }
        }
        Toast.makeText(this, "没有找到可用的浏览器，请手动打开：" + first, Toast.LENGTH_LONG).show();
    }

    private PackageInfo readArchiveInfoSafe(File apk) {
        String path = apk.getAbsolutePath();
        int[] flagSets = new int[]{ apkSignatureFlags(), PackageManager.GET_SIGNATURES };
        PackageInfo fallback = null;
        for (int i = 0; i < flagSets.length; i++) {
            try {
                PackageInfo pi = getPackageManager().getPackageArchiveInfo(path, flagSets[i]);
                if (pi != null) {
                    fallback = pi;
                    if (!signerSet(pi).isEmpty()) return pi;
                }
            } catch (Exception ignored) {
            }
        }
        return fallback;
    }

    private void grantInstallUriQuietly(Intent intent, Uri uri) {
        try {
            intent.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION);
            List<android.content.pm.ResolveInfo> list = getPackageManager().queryIntentActivities(intent, 0);
            if (list != null) {
                for (android.content.pm.ResolveInfo ri : list) {
                    if (ri != null && ri.activityInfo != null && ri.activityInfo.packageName != null) {
                        try {
                            grantUriPermission(ri.activityInfo.packageName, uri, Intent.FLAG_GRANT_READ_URI_PERMISSION);
                        } catch (Exception ignored) {}
                    }
                }
            }
        } catch (Exception ignored) {}
    }

    private boolean tryStartInstallIntents(Uri uri) {
        Intent viewWithClip = new Intent(Intent.ACTION_VIEW);
        viewWithClip.setDataAndType(uri, "application/vnd.android.package-archive");
        viewWithClip.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION | Intent.FLAG_ACTIVITY_NEW_TASK);
        viewWithClip.setClipData(ClipData.newRawUri("qiantidu.apk", uri));

        Intent viewPlain = new Intent(Intent.ACTION_VIEW);
        viewPlain.setDataAndType(uri, "application/vnd.android.package-archive");
        viewPlain.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION | Intent.FLAG_ACTIVITY_NEW_TASK);

        Intent installPkg = new Intent(Intent.ACTION_INSTALL_PACKAGE);
        installPkg.setData(uri);
        installPkg.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION | Intent.FLAG_ACTIVITY_NEW_TASK);

        Intent[] candidates = new Intent[]{ viewWithClip, viewPlain, installPkg };
        for (int i = 0; i < candidates.length; i++) {
            Intent it = candidates[i];
            grantInstallUriQuietly(it, uri);
            try {
                startActivity(it);
                return true;
            } catch (Exception ignored) {
            }
        }
        return false;
    }

    private boolean launchInstallIntents(File apk) {
        try {
            Uri uri = FileProvider.getUriForFile(this, getPackageName() + ".fileprovider", apk);
            if (tryStartInstallIntents(uri)) return true;
        } catch (Exception ignored) {}
        // Fallback to app-internal cache storage (avoids external storage / FUSE path issues).
        try {
            File dir = new File(getCacheDir(), "updates");
            if (!dir.exists()) dir.mkdirs();
            // Named qiantidu-pending.apk so cleanupLegacyUpdateCache() never deletes it during install.
            File internalApk = new File(dir, "qiantidu-pending.apk");
            if (internalApk.exists()) internalApk.delete();
            FileInputStream in = new FileInputStream(apk);
            try {
                FileOutputStream out = new FileOutputStream(internalApk);
                try {
                    byte[] buf = new byte[64 * 1024];
                    int n;
                    while ((n = in.read(buf)) > 0) out.write(buf, 0, n);
                    out.flush();
                } finally {
                    try { out.close(); } catch (Exception ignored) {}
                }
            } finally {
                try { in.close(); } catch (Exception ignored) {}
            }
            if (internalApk.isFile() && internalApk.length() > 0L) {
                Uri cUri = FileProvider.getUriForFile(this, getPackageName() + ".fileprovider", internalApk);
                if (tryStartInstallIntents(cUri)) return true;
            }
        } catch (Exception ignored) {}
        return false;
    }

    private void shareUpdateApkForInstall(File externalApk) {
        try { shareApkFile(externalApk); return; } catch (Exception ignored) {}
        try {
            File internalApk = new File(new File(getCacheDir(), "updates"), "qiantidu-pending.apk");
            if (internalApk.isFile()) { shareApkFile(internalApk); return; }
        } catch (Exception ignored) {}
        shareAppText();
    }

    private void showInstallFallbackDialog(final File apk) {
        try {
            new AlertDialog.Builder(this)
                    .setTitle("无法自动拉起安装器")
                    .setMessage("安装包已下载并通过版本与签名校验，但系统没有响应安装请求。\n\n可直接在浏览器下载最新安装包并点击安装（覆盖安装不会丢失题库与记录），或把已下载的安装包分享出去。")
                    .setPositiveButton("浏览器下载", (dialog, which) -> openUpdateInBrowserInternal(true))
                    .setNeutralButton("分享安装包", (dialog, which) -> shareUpdateApkForInstall(apk))
                    .setNegativeButton("关闭", null)
                    .show();
        } catch (Exception e) {
            Toast.makeText(this, "安装包已就绪，正在改用浏览器下载最新版。", Toast.LENGTH_LONG).show();
            openUpdateInBrowserInternal(true);
        }
    }

    private void installApk(File apk) {
        try {
            if (apk == null || !apk.isFile()) {
                Toast.makeText(this, "安装包不存在，请重新下载", Toast.LENGTH_LONG).show();
                return;
            }
            PackageInfo info = readArchiveInfoSafe(apk);
            long ver = (info == null) ? 0 : (Build.VERSION.SDK_INT >= 28 ? info.getLongVersionCode() : info.versionCode);
            boolean pkgAndSignOk = info != null && getPackageName().equals(info.packageName) && hasTrustedSignature(info);
            if (!pkgAndSignOk) {
                pendingInstallApk = null;
                try { apk.delete(); } catch (Exception ignored) {}
                Toast.makeText(this, "安装包校验未通过，已拒绝安装", Toast.LENGTH_LONG).show();
                return;
            }
            if (ver <= BuildConfig.VERSION_CODE) {
                pendingInstallApk = null;
                try { apk.delete(); } catch (Exception ignored) {}
                Toast.makeText(this, "当前已是相同或更新版本，无需重复安装。", Toast.LENGTH_LONG).show();
                return;
            }
            boolean canInstall = true;
            try { canInstall = getPackageManager().canRequestPackageInstalls(); } catch (Exception ignored) {}
            if (!canInstall) {
                pendingInstallApk = apk;
                pendingInstallSince = System.currentTimeMillis();
                pendingInstallPromptAt = System.currentTimeMillis();
                Toast.makeText(this, "请允许千题渡安装未知应用，授权后返回会自动继续", Toast.LENGTH_LONG).show();
                boolean openedSettings = false;
                try {
                    Intent settings = new Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES, Uri.parse("package:" + getPackageName()));
                    settings.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
                    startActivity(settings);
                    openedSettings = true;
                } catch (Exception ignored) {}
                if (!openedSettings) {
                    try {
                        Intent details = new Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:" + getPackageName()));
                        details.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
                        startActivity(details);
                        openedSettings = true;
                    } catch (Exception ignored) {}
                }
                if (openedSettings) return;
                pendingInstallApk = null;
            }
            if (!launchInstallIntents(apk)) {
                pendingInstallApk = null;
                showInstallFallbackDialog(apk);
            }
        } catch (Exception e) {
            pendingInstallApk = null;
            if (apk != null && apk.isFile()) showInstallFallbackDialog(apk);
            else Toast.makeText(this, "无法启动安装，请使用浏览器下载最新安装包。", Toast.LENGTH_LONG).show();
        }
    }

    @Override
    protected void onDestroy() {
        unregisterDisplayListener();
        unregisterUpdateDownloadReceiver();
        cancelUpdateStallWatchdog();
        if (updateDialog != null) { try { updateDialog.dismiss(); } catch (Exception ignored) {} updateDialog = null; }
        if (updateInfoDialog != null) { try { updateInfoDialog.dismiss(); } catch (Exception ignored) {} updateInfoDialog = null; }
        if (jsAlertDialog != null) { try { jsAlertDialog.dismiss(); } catch (Exception ignored) {} jsAlertDialog = null; }
        pendingInstallApk = null;
        if (webView != null) {
            final WebView wb = webView;
            try {
                if (root != null) root.removeView(wb);
            } catch (Exception ignored) {}
            try { wb.stopLoading(); } catch (Exception ignored) {}
            currentPageUrl = "about:blank";
            try { wb.loadUrl("about:blank"); } catch (Exception ignored) {}
            try { wb.clearHistory(); } catch (Exception ignored) {}
            aiRequestSeq.incrementAndGet();
            ocrRequestSeq.incrementAndGet();
            try { if (aiActiveCall != null) aiActiveCall.cancel(); } catch (Exception ignored) {}
            aiActiveCall = null;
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
     * Re-ask for the highest supported refresh rate during real interaction.
     * Some systems lower an idle window to 60Hz; asking again when the user
     * touches or scrolls keeps scrolling and animations at the panel's best
     * rate without fighting the system while the screen is genuinely idle.
     */
    private void requestMaxRefreshRate() {
        // 手动锁帧模式下不再自动追最高刷新率，统一按用户选择的档位应用
        applyMaxRefreshRate();
    }

    /**
     * Ask the system for the highest refresh-rate display mode that matches the
     * current resolution. WebView renders in step with the window, so this is
     * what raises the whole app (animations, scrolling and handwriting) above
     * the default 60Hz that many tablets impose on non-opted-in apps.
     */
    private void applyMaxRefreshRate() {
        boolean changed = false;
        try {
            int targetHz = getSharedPreferences("qiantidu_display", MODE_PRIVATE).getInt("forced_refresh_hz", 0);
            Display display = currentDisplay();
            if (display == null) return;
            WindowManager.LayoutParams lp = getWindow().getAttributes();
            if (targetHz <= 0) {
                // 跟随系统：仅在之前强制过窗口帧率时清除强制参数
                if (lp.preferredRefreshRate != 0f || lp.preferredDisplayModeId != 0) {
                    lp.preferredRefreshRate = 0f;
                    lp.preferredDisplayModeId = 0;
                    getWindow().setAttributes(lp);
                    changed = true;
                }
                lastRequestedRefreshRate = display.getRefreshRate();
            } else {
                Display.Mode[] modes = display.getSupportedModes();
                Display.Mode best = null;
                float bestRate = 0f;
                if (modes != null && modes.length > 0) {
                    Display.Mode cur = null;
                    try { cur = display.getMode(); } catch (Throwable ignored) {}
                    for (int pass = 0; pass < 2 && best == null; pass++) {
                        float bestDiff = Float.MAX_VALUE;
                        for (Display.Mode m : modes) {
                            float r = modeRefreshRate(m);
                            if (pass == 0 && cur != null && (m.getPhysicalWidth() != cur.getPhysicalWidth() || m.getPhysicalHeight() != cur.getPhysicalHeight())) continue;
                            float diff = Math.abs(r - (float) targetHz);
                            if (diff < bestDiff - 0.01f || (Math.abs(diff - bestDiff) < 0.01f && r > bestRate)) {
                                bestDiff = diff;
                                best = m;
                                bestRate = r;
                            }
                        }
                    }
                }
                if (best != null) {
                    lastRequestedRefreshRate = bestRate;
                    if (lp.preferredDisplayModeId != best.getModeId() || Math.abs(lp.preferredRefreshRate - bestRate) > 0.01f) {
                        lp.preferredDisplayModeId = best.getModeId();
                        lp.preferredRefreshRate = bestRate;
                        getWindow().setAttributes(lp);
                        changed = true;
                    }
                }
            }
        } catch (Throwable ignored) {}
        refreshModeInfo();
        if (changed) scheduleRefreshInfoRefresh();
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
            obj.put("selected", getSharedPreferences("qiantidu_display", MODE_PRIVATE).getInt("forced_refresh_hz", 0));
            java.util.TreeSet<Integer> rateSet = new java.util.TreeSet<Integer>();
            if (modes != null) {
                for (int pass = 0; pass < 2; pass++) {
                    for (Display.Mode m : modes) {
                        if (pass == 0 && mode != null && (m.getPhysicalWidth() != mode.getPhysicalWidth() || m.getPhysicalHeight() != mode.getPhysicalHeight())) continue;
                        int r = Math.round(m.getRefreshRate());
                        if (r > 0) rateSet.add(r);
                    }
                    if (!rateSet.isEmpty()) break;
                }
            }
            obj.put("rates", new JSONArray(rateSet));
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

    private void sendAiResult(final int seq, final boolean ok, final int status, final String body, final String error) {
        runOnUiThread(new Runnable() {
            @Override
            public void run() {
                if (seq != aiRequestSeq.get()) return;
                try {
                    JSONObject obj = new JSONObject();
                    obj.put("ok", ok);
                    obj.put("status", status);
                    obj.put("body", body == null ? "" : body);
                    obj.put("error", error == null ? "" : error);
                    if (webView == null || isFinishing() || isDestroyed()) return;
                    String script = "window._aiResult && window._aiResult(" + obj.toString() + ")";
                    webView.evaluateJavascript(script, null);
                } catch (Exception e) { }
            }
        });
    }

    private void sendOcrResult(final int seq, final boolean ok, final String text, final String error) {
        runOnUiThread(new Runnable() {
            @Override
            public void run() {
                if (seq != ocrRequestSeq.get()) return;
                try {
                    JSONObject obj = new JSONObject();
                    obj.put("ok", ok);
                    obj.put("text", text == null ? "" : text);
                    obj.put("error", error == null ? "" : error);
                    if (webView == null || isFinishing() || isDestroyed()) return;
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
        android.graphics.BitmapFactory.Options bounds = new android.graphics.BitmapFactory.Options();
        bounds.inJustDecodeBounds = true;
        InputStream bis = null;
        try {
            bis = getContentResolver().openInputStream(uri);
            if (bis == null) throw new Exception("打不开图片");
            BitmapFactory.decodeStream(bis, null, bounds);
        } finally {
            if (bis != null) { try { bis.close(); } catch (Exception ignored) {} }
        }
        if (bounds.outWidth <= 0 || bounds.outHeight <= 0) throw new Exception("图片解析失败");
        int sample = 1;
        int maxSide = Math.max(bounds.outWidth, bounds.outHeight);
        while (maxSide / (sample * 2) >= 2200) sample *= 2;
        android.graphics.BitmapFactory.Options opts = new android.graphics.BitmapFactory.Options();
        opts.inSampleSize = sample;
        InputStream is = null;
        Bitmap bitmap = null;
        try {
            is = getContentResolver().openInputStream(uri);
            if (is == null) throw new Exception("打不开图片");
            bitmap = BitmapFactory.decodeStream(is, null, opts);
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
            Text result = Tasks.await(recognizer.process(InputImage.fromBitmap(work, 0)), 45, TimeUnit.SECONDS);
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
            if (end - start > 50) end = start + 50;
            if (end <= start) end = Math.min(total, start + 1);
            for (int i = start; i < end; i++) {
                PdfRenderer.Page page = renderer.openPage(i);
                Bitmap bitmap = null;
                try {
                    int pageWidth = page.getWidth();
                    int pageHeight = page.getHeight();
                    if (pageWidth <= 0 || pageHeight <= 0) throw new Exception("PDF 页面尺寸无效");
                    float scale = Math.min(1400f / pageWidth, 2400f / pageHeight);
                    int width = Math.max(1, Math.round(pageWidth * scale));
                    int height = Math.max(1, Math.round(pageHeight * scale));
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

    private static boolean isAllowedAiUrl(String raw) {
        try {
            Uri u = Uri.parse(raw);
            if (!"https".equalsIgnoreCase(u.getScheme())) return false;
            String host = u.getHost();
            if (host == null || host.isEmpty()) return false;
            if (u.getUserInfo() != null && !u.getUserInfo().isEmpty()) return false;
            String h = host.toLowerCase(java.util.Locale.ROOT);
            if (h.equals("localhost") || h.endsWith(".localhost") || h.endsWith(".local")) return false;
            if (h.equals("127.0.0.1") || h.equals("0.0.0.0") || h.startsWith("0.") || h.equals("::1") || h.equals("[::1]")) return false;
            if (h.matches("[0-9.]+") || h.indexOf(':') >= 0) {
                String literal = (h.startsWith("[") && h.endsWith("]")) ? h.substring(1, h.length() - 1) : h;
                InetAddress la = InetAddress.getByName(literal);
                if (isNonPublicIp(la)) return false;
                return true;
            }
            if (h.startsWith("10.") || h.startsWith("192.168.") || h.startsWith("169.254.")) return false;
            if (h.startsWith("172.")) {
                int dot = h.indexOf('.', 4);
                if (dot > 0) {
                    int second = Integer.parseInt(h.substring(4, dot));
                    if (second >= 16 && second <= 31) return false;
                }
            }
            return true;
        } catch (Exception e) {
            return false;
        }
    }

    private class Bridge {
        // @JavascriptInterface methods run on WebView's JavaBridge thread. Never call
        // webView.getUrl() (or any other WebView API) here: many WebView builds throw
        // "Must be called on the UI thread", which previously disabled storage, AI and FPS.
        private boolean callerTrusted() {
            if (webView == null) return false;
            String url = currentPageUrl;
            if (url == null || url.isEmpty()) return false;
            try {
                Uri uri = Uri.parse(url);
                if (!"file".equalsIgnoreCase(uri.getScheme())) return false;
                String host = uri.getHost();
                if (host != null && !host.isEmpty()) return false;
                String path = uri.getPath();
                if (path == null || !path.startsWith("/android_asset/")) return false;
                return path.indexOf("..") < 0 && path.indexOf('\\') < 0;
            } catch (Throwable ignored) {
                return false;
            }
        }

        private final Object storeLock = new Object();
        private FileOutputStream storeWriteStream = null;
        private String storeReadText = null;

        private File storeFileFor(int which) {
            File dir = MainActivity.this.getFilesDir();
            if (which == 1) return new File(dir, "qiantidu-store.bak.json");
            return new File(dir, "qiantidu-store.json");
        }

        private File storeTmpFileFor() {
            return new File(MainActivity.this.getFilesDir(), "qiantidu-store.tmp");
        }

        private String readStoreText(File f) throws Exception {
            InputStreamReader reader = new InputStreamReader(new FileInputStream(f), StandardCharsets.UTF_8);
            try {
                StringBuilder sb = new StringBuilder((int) Math.min(Integer.MAX_VALUE - 8, f.length() + 1024));
                char[] buf = new char[8192];
                int n;
                while ((n = reader.read(buf)) != -1) sb.append(buf, 0, n);
                return sb.toString();
            } finally {
                try { reader.close(); } catch (Exception ignored) {}
            }
        }

        // The main data store is a JSON file in the app's private directory. JS reads and
        // writes it in chunks so large question banks with images never hit the WebView
        // JS-bridge transaction limit and never depend on localStorage's small quota.
        @JavascriptInterface
        public int storeLoadOpen(int which) {
            if (!callerTrusted()) return -2;
            synchronized (storeLock) {
                try {
                    File f = storeFileFor(which == 1 ? 1 : 0);
                    if (!f.isFile() || f.length() <= 0) {
                        if (which != 1) {
                            File bak = storeFileFor(1);
                            if (bak.isFile() && bak.length() > 0) f = bak;
                        }
                    }
                    if (!f.isFile() || f.length() <= 0) {
                        storeReadText = null;
                        return -1;
                    }
                    if (f.length() > 256L * 1024 * 1024) {
                        storeReadText = null;
                        return -2;
                    }
                    storeReadText = readStoreText(f);
                    return storeReadText.length();
                } catch (Throwable e) {
                    storeReadText = null;
                    return -2;
                }
            }
        }

        @JavascriptInterface
        public String storeLoadChunk(int start, int count) {
            if (!callerTrusted()) return "";
            synchronized (storeLock) {
                if (storeReadText == null) return "";
                int len = storeReadText.length();
                if (start < 0 || start >= len || count <= 0) return "";
                int want = Math.min(count, 1000000);
                int end = Math.min(len, start + want);
                if (end < len) {
                    char pairChar = storeReadText.charAt(end - 1);
                    int pairCode = (int) pairChar;
                    if (pairCode >= 0xD800 && pairCode <= 0xDBFF) end--;
                }
                if (end <= start) end = Math.min(len, start + 1);
                return storeReadText.substring(start, end);
            }
        }

        @JavascriptInterface
        public void storeLoadClose() {
            if (!callerTrusted()) return;
            synchronized (storeLock) {
                storeReadText = null;
            }
        }

        @JavascriptInterface
        public boolean storeSaveBegin() {
            if (!callerTrusted()) return false;
            synchronized (storeLock) {
                try {
                    if (storeWriteStream != null) {
                        try { storeWriteStream.close(); } catch (Exception ignored) {}
                        storeWriteStream = null;
                    }
                    storeWriteStream = new FileOutputStream(storeTmpFileFor(), false);
                    return true;
                } catch (Exception e) {
                    storeWriteStream = null;
                    return false;
                }
            }
        }

        @JavascriptInterface
        public boolean storeSaveChunk(String chunk) {
            if (!callerTrusted()) return false;
            synchronized (storeLock) {
                if (storeWriteStream == null) return false;
                try {
                    storeWriteStream.write((chunk == null ? "" : chunk).getBytes(StandardCharsets.UTF_8));
                    return true;
                } catch (Exception e) {
                    return false;
                }
            }
        }

        @JavascriptInterface
        public String storeSaveCommit() {
            if (!callerTrusted()) return "";
            synchronized (storeLock) {
                if (storeWriteStream == null) return "没有开始保存";
                try {
                    storeWriteStream.flush();
                    try { storeWriteStream.getFD().sync(); } catch (java.io.SyncFailedException ignored) {}
                    storeWriteStream.close();
                    storeWriteStream = null;
                    storeReadText = null;
                    File tmp = storeTmpFileFor();
                    if (!tmp.isFile() || tmp.length() <= 0) return "保存文件为空";
                    File cur = storeFileFor(0);
                    File bak = storeFileFor(1);
                    if (bak.exists() && !bak.delete()) return "无法清理旧备份";
                    if (cur.exists() && !cur.renameTo(bak)) return "无法备份旧数据";
                    if (!tmp.renameTo(cur)) {
                        if (!cur.exists() && bak.exists()) bak.renameTo(cur);
                        return "无法保存数据";
                    }
                    return "";
                } catch (Exception e) {
                    try { if (storeWriteStream != null) storeWriteStream.close(); } catch (Exception ignored) {}
                    storeWriteStream = null;
                    return "保存失败";
                }
            }
        }

        @JavascriptInterface
        public void storeSaveAbort() {
            if (!callerTrusted()) return;
            synchronized (storeLock) {
                try { if (storeWriteStream != null) storeWriteStream.close(); } catch (Exception ignored) {}
                storeWriteStream = null;
                try { storeTmpFileFor().delete(); } catch (Exception ignored) {}
            }
        }

        @JavascriptInterface
        public long storeFreeBytes() {
            if (!callerTrusted()) return -1L;
            try {
                return MainActivity.this.getFilesDir().getUsableSpace();
            } catch (Exception e) {
                return -1L;
            }
        }

        @JavascriptInterface
        public void haptic() {
            if (!callerTrusted()) return;
            runOnUiThread(new Runnable() {
                @Override
                public void run() {
                    if (webView != null) webView.performHapticFeedback(HapticFeedbackConstants.KEYBOARD_TAP);
                }
            });
        }

        @JavascriptInterface
        public void toast(final String message) {
            if (!callerTrusted()) return;
            runOnUiThread(new Runnable() {
                @Override
                public void run() {
                    try {
                        Toast.makeText(MainActivity.this, message == null ? "" : message, Toast.LENGTH_LONG).show();
                    } catch (Exception ignored) {}
                }
            });
        }

        @JavascriptInterface
        public void checkUpdate(final String mode) {
            if (!callerTrusted()) return;
            final boolean manual = "manual".equals(mode);
            runOnUiThread(new Runnable() {
                @Override
                public void run() {
                    checkForUpdate(manual);
                }
            });
        }

        @JavascriptInterface
        public void setUpdateMirror(final boolean enabled) {
            if (!callerTrusted()) return;
            runOnUiThread(new Runnable() {
                @Override
                public void run() {
                    try {
                        getSharedPreferences("qiantidu_update", MODE_PRIVATE).edit()
                                .putBoolean("mirror_update", enabled)
                                .apply();
                    } catch (Exception ignored) {}
                }
            });
        }

        @JavascriptInterface
        public void openUpdateInBrowser(final boolean mirrorFirst) {
            if (!callerTrusted()) return;
            runOnUiThread(new Runnable() {
                @Override
                public void run() {
                    openUpdateInBrowserInternal(mirrorFirst);
                }
            });
        }

        @JavascriptInterface
        public String updateProgress() {
            if (!callerTrusted()) return "";
            try {
                SharedPreferences prefs = getSharedPreferences("qiantidu_update", MODE_PRIVATE);
                long id = prefs.getLong("pending_download_id", -1L);
                if (id <= 0L) id = updateDownloadId;
                String versionName = prefs.getString("pending_version_name", "");
                JSONObject out = new JSONObject();
                out.put("versionName", versionName == null ? "" : versionName);
                if ("internal".equals(prefs.getString("pending_mode", ""))) {
                    int internalTarget = prefs.getInt("pending_target_version", 0);
                    if (internalTarget > 0 && internalTarget <= BuildConfig.VERSION_CODE) {
                        runOnUiThread(new Runnable() {
                            @Override
                            public void run() {
                                cleanupStaleUpdateDownload(-1L);
                            }
                        });
                        out.put("active", false);
                        out.put("state", "idle");
                        out.put("percent", -1);
                        return out.toString();
                    }
                    final String internalState = prefs.getString("pending_download_state", "preparing");
                    long internalDownloaded = prefs.getLong("pending_downloaded_bytes", 0L);
                    long internalTotal = prefs.getLong("pending_total_bytes", 0L);
                    if (internalTotal <= 0L) internalTotal = prefs.getLong("pending_apk_size", 0L);
                    boolean internalActive = "preparing".equals(internalState) || "running".equals(internalState);
                    if (internalActive && !UpdateService.INTERNAL_ACTIVE) {
                        runOnUiThread(new Runnable() {
                            @Override
                            public void run() {
                                failInternalUpdate("更新下载中断", "后台下载没有继续，请重试。");
                            }
                        });
                        out.put("active", false);
                        out.put("state", "idle");
                        out.put("percent", -1);
                        return out.toString();
                    }
                    int internalPercent = -1;
                    if (internalTotal > 0L) {
                        internalPercent = (int) Math.max(0L, Math.min(100L, internalDownloaded * 100L / internalTotal));
                    }
                    out.put("active", internalActive);
                    out.put("state", internalState);
                    out.put("percent", internalPercent);
                    out.put("downloaded", internalDownloaded);
                    out.put("total", internalTotal);
                    return out.toString();
                }
                if (id <= 0L) {
                    out.put("active", false);
                    out.put("state", "idle");
                    out.put("percent", -1);
                    return out.toString();
                }
                int target = prefs.getInt("pending_target_version", 0);
                if (target > 0 && target <= BuildConfig.VERSION_CODE) {
                    final long staleId = id;
                    runOnUiThread(new Runnable() {
                        @Override
                        public void run() {
                            cleanupStaleUpdateDownload(staleId);
                        }
                    });
                    out.put("active", false);
                    out.put("state", "idle");
                    out.put("percent", -1);
                    return out.toString();
                }
                DownloadManager dm = updateDownloadManager();
                if (dm == null) {
                    out.put("active", false);
                    out.put("state", "idle");
                    out.put("percent", -1);
                    return out.toString();
                }
                int status = -1;
                long downloaded = 0L;
                long total = -1L;
                Cursor cursor = null;
                try {
                    cursor = dm.query(new DownloadManager.Query().setFilterById(id));
                    if (cursor != null && cursor.moveToFirst()) {
                        status = cursor.getInt(cursor.getColumnIndex(DownloadManager.COLUMN_STATUS));
                        downloaded = cursor.getLong(cursor.getColumnIndex(DownloadManager.COLUMN_BYTES_DOWNLOADED_SO_FAR));
                        total = cursor.getLong(cursor.getColumnIndex(DownloadManager.COLUMN_TOTAL_SIZE_BYTES));
                    }
                } finally {
                    if (cursor != null) { try { cursor.close(); } catch (Exception ignored) {} }
                }
                String state = "idle";
                boolean active = false;
                if (status == DownloadManager.STATUS_PENDING || status == DownloadManager.STATUS_RUNNING || status == DownloadManager.STATUS_PAUSED) {
                    active = true;
                    state = "running";
                } else if (status == DownloadManager.STATUS_SUCCESSFUL) {
                    state = "successful";
                } else if (status == DownloadManager.STATUS_FAILED) {
                    state = "failed";
                }
                if (total <= 0L) {
                    try {
                        long expectedTotal = prefs.getLong("pending_total_bytes", 0L);
                        if (expectedTotal <= 0L) expectedTotal = prefs.getLong("pending_apk_size", 0L);
                        if (expectedTotal > 0L) total = expectedTotal;
                    } catch (Exception ignored) {}
                }
                int percent = -1;
                if (total > 0L) {
                    percent = (int) Math.max(0L, Math.min(100L, downloaded * 100L / total));
                }
                out.put("active", active);
                out.put("state", state);
                out.put("percent", percent);
                out.put("downloaded", downloaded);
                out.put("total", total);
                return out.toString();
            } catch (Exception e) {
                return "{\"active\":false,\"state\":\"error\",\"percent\":-1}";
            }
        }

        @JavascriptInterface
        public void startUpdate(final int versionCode) {
            if (!callerTrusted()) return;
            runOnUiThread(new Runnable() {
                @Override
                public void run() {
                    if (versionCode <= BuildConfig.VERSION_CODE) return;
                    downloadUpdate(versionCode);
                }
            });
        }

        @JavascriptInterface
        public void skipUpdate(final int versionCode) {
            if (!callerTrusted()) return;
            runOnUiThread(new Runnable() {
                @Override
                public void run() {
                    try {
                        getSharedPreferences("qiantidu_update", MODE_PRIVATE).edit()
                                .putInt("skipped_version", versionCode)
                                .apply();
                    } catch (Exception ignored) {}
                }
            });
        }

        @JavascriptInterface
        public String appVersion() {
            if (!callerTrusted()) return "";
            return BuildConfig.VERSION_NAME;
        }

        @JavascriptInterface
        public void shareApp() {
            if (!callerTrusted()) return;
            shareAppAsync();
        }

        @JavascriptInterface
        public void shareAppLink() {
            if (!callerTrusted()) return;
            runOnUiThread(new Runnable() {
                @Override
                public void run() {
                    shareAppText();
                }
            });
        }

        @JavascriptInterface
        public String screenRefreshInfo() {
            if (!callerTrusted()) return "";
            return refreshInfoJson == null ? "" : refreshInfoJson;
        }

        @JavascriptInterface
        public String setRefreshRate(final int hz) {
            if (!callerTrusted()) return "";
            final int cleanHz = (hz >= 30 && hz <= 240) ? hz : 0;
            try {
                // commit() updates the in-memory preference synchronously so the return value
                // below always reports the newly selected rate, not the previous one.
                boolean saved = getSharedPreferences("qiantidu_display", MODE_PRIVATE)
                        .edit().putInt("forced_refresh_hz", cleanHz).commit();
                if (!saved) return "";
                if (Looper.myLooper() == Looper.getMainLooper()) {
                    applyMaxRefreshRate();
                } else {
                    final CountDownLatch latch = new CountDownLatch(1);
                    runOnUiThread(new Runnable() {
                        @Override
                        public void run() {
                            try { applyMaxRefreshRate(); } finally { latch.countDown(); }
                        }
                    });
                    if (!latch.await(3, TimeUnit.SECONDS)) return "";
                }
            } catch (InterruptedException e) {
                Thread.currentThread().interrupt();
                return "";
            } catch (Throwable ignored) {
                return "";
            }
            return refreshInfoJson == null ? "" : refreshInfoJson;
        }

        @JavascriptInterface
        public void keepHighRefresh() {
            if (!callerTrusted()) return;
            runOnUiThread(new Runnable() {
                @Override
                public void run() {
                    requestMaxRefreshRate();
                }
            });
        }

        @JavascriptInterface
        public void releaseMemory() {
            if (!callerTrusted()) return;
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
            if (!callerTrusted()) return;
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
        public boolean saveText(final String name, final String text) {
            if (!callerTrusted()) return false;
            synchronized (Bridge.this) {
                if (pendingText != null) return false;
                pendingName = name;
                pendingText = text;
            }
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
                        synchronized (Bridge.this) {
                            pendingName = null;
                            pendingText = null;
                        }
                        reportTextSaved(false);
                        Toast.makeText(MainActivity.this, "无法打开保存位置", Toast.LENGTH_SHORT).show();
                    }
                }
            });
            return true;
        }

        @JavascriptInterface
        public void ocrLastFile(final String name) {
            if (!callerTrusted()) return;
            ocrLastFile(name, "1", "10");
        }

        @JavascriptInterface
        public void ocrLastFile(final String name, final String from, final String to) {
            if (!callerTrusted()) return;
            final int seq = ocrRequestSeq.incrementAndGet();
            final Uri uri = lastPickedUri;
            if (uri == null) {
                sendOcrResult(seq, false, "", "没有拿到文件");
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
                        sendOcrResult(seq, true, result, "");
                    } catch (Throwable e) {
                        String msg = (e instanceof OutOfMemoryError)
                                ? "图片或 PDF 内存占用过大，请缩小页码范围后重试"
                                : (e.getMessage() == null ? "OCR 识别失败" : e.getMessage());
                        sendOcrResult(seq, false, "", msg);
                    }
                }
            }).start();
        }

        @JavascriptInterface
        public boolean aiRequest(final String url, final String key, final String body) {
            if (!callerTrusted()) return false;
            final int seq = aiRequestSeq.incrementAndGet();
            try { if (MainActivity.this.aiActiveCall != null) MainActivity.this.aiActiveCall.cancel(); } catch (Exception ignored) {}
            new Thread(new Runnable() {
                @Override
                public void run() {
                    int status = 0;
                    String response = "";
                    String error = "";
                    Call call = null;
                    try {
                        if (url == null || !isAllowedAiUrl(url)) {
                            error = "API 地址必须为公网 https:// 地址（禁止明文与内网地址）";
                        } else {
                            Request.Builder rb = new Request.Builder()
                                    .url(url)
                                    .header("Accept", "application/json")
                                    .header("User-Agent", "Qiantidu/1.0")
                                    .post(RequestBody.create(body == null ? "" : body, JSON_MEDIA));
                            if (key != null && !key.isEmpty()) {
                                rb.header("Authorization", "Bearer " + key);
                            }
                            Request req = rb.build();
                            call = AI_CLIENT.newCall(req);
                            MainActivity.this.aiActiveCall = call;
                            try (Response resp = call.execute()) {
                                status = resp.code();
                                ResponseBody rb2 = resp.body();
                                response = rb2 == null ? "" : rb2.string();
                            }
                        }
                    } catch (Exception e) {
                        error = e.getMessage() == null ? "网络请求失败" : e.getMessage();
                    }
                    if (MainActivity.this.aiActiveCall == call) MainActivity.this.aiActiveCall = null;
                    sendAiResult(seq, error.isEmpty() && status >= 200 && status < 300, status, response, error);
                }
            }).start();
            return true;
        }

        @JavascriptInterface
        public boolean paperFetch(final String reqId, final String url) {
            if (!callerTrusted()) return false;
            if (reqId == null || !reqId.matches("[0-9]{1,12}")) return false;
            if (!isAllowedPaperUrl(url)) return false;
            new Thread(new Runnable() {
                @Override
                public void run() {
                    int status = 0;
                    String body = "";
                    String error = "";
                    try {
                        Request req = new Request.Builder()
                                .url(url)
                                .header("Accept", "application/json")
                                .header("User-Agent", "Qiantidu/1.0")
                                .get()
                                .build();
                        try (Response resp = PAPER_CLIENT.newCall(req).execute()) {
                            status = resp.code();
                            ResponseBody rb = resp.body();
                            body = rb == null ? "" : rb.string();
                            if (body.length() > 8 * 1024 * 1024) {
                                error = "试卷文件过大";
                                body = "";
                            } else if (status < 200 || status >= 300) {
                                body = "";
                            }
                        }
                    } catch (Exception e) {
                        error = e.getMessage() == null ? "原生网络请求失败" : e.getMessage();
                    }
                    sendPaperResult(reqId, error.isEmpty() && status >= 200 && status < 300, status, body, error);
                }
            }).start();
            return true;
        }
    }

    private void sendPaperResult(final String reqId, final boolean ok, final int status, final String body, final String error) {
        runOnUiThread(new Runnable() {
            @Override
            public void run() {
                try {
                    if (webView == null || isFinishing() || isDestroyed()) return;
                    JSONObject obj = new JSONObject();
                    obj.put("ok", ok);
                    obj.put("status", status);
                    obj.put("body", body == null ? "" : body);
                    obj.put("error", error == null ? "" : error);
                    String json = obj.toString().replace("\u2028", "\\u2028").replace("\u2029", "\\u2029");
                    String script = "window.__paperNativeDone && window.__paperNativeDone(\"" + reqId + "\"," + json + ")";
                    webView.evaluateJavascript(script, null);
                } catch (Exception ignored) { }
            }
        });
    }
}
EOF

cat > app/src/main/java/com/jlsjy/app/UpdateService.java <<'EOF'
package com.jlsjy.app;

import android.app.DownloadManager;
import android.app.Notification;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.app.Service;
import android.content.Intent;
import android.content.SharedPreferences;
import android.content.pm.ServiceInfo;
import android.database.Cursor;
import android.os.Build;
import android.os.Handler;
import android.os.IBinder;
import android.os.Looper;

import java.io.File;
import java.io.FileInputStream;
import java.io.FileOutputStream;
import java.io.InputStream;
import java.util.ArrayList;

import okhttp3.Call;
import okhttp3.OkHttpClient;
import okhttp3.Request;
import okhttp3.Response;
import okhttp3.ResponseBody;

public class UpdateService extends Service {
    public static final String CHANNEL_ID = "qiantidu_update_progress";
    public static final int NOTIFICATION_ID = 42001;
    public static final String EXTRA_DOWNLOAD_ID = "download_id";
    public static final String EXTRA_INTERNAL = "internal_download";
    public static final String EXTRA_URLS = "download_urls";
    public static final String ACTION_UPDATE_DONE = "com.jlsjy.app.action.UPDATE_DOWNLOAD_DONE";
    public static volatile boolean INTERNAL_ACTIVE = false;

    private Handler handler;
    private DownloadManager downloadManager;
    private long downloadId = -1L;
    private boolean running = false;
    private int lastPercent = -2;
    private String lastContent = "";
    private volatile boolean internalRunning = false;
    private volatile boolean internalCancelled = false;
    private volatile Call internalCall = null;
    private Thread internalThread = null;

    private final Runnable pollRunnable = new Runnable() {
        @Override
        public void run() {
            if (!running) return;
            try {
                int status = -1;
                long downloaded = 0L;
                long total = -1L;
                Cursor cursor = null;
                try {
                    cursor = downloadManager.query(new DownloadManager.Query().setFilterById(downloadId));
                    if (cursor != null && cursor.moveToFirst()) {
                        status = cursor.getInt(cursor.getColumnIndex(DownloadManager.COLUMN_STATUS));
                        downloaded = cursor.getLong(cursor.getColumnIndex(DownloadManager.COLUMN_BYTES_DOWNLOADED_SO_FAR));
                        total = cursor.getLong(cursor.getColumnIndex(DownloadManager.COLUMN_TOTAL_SIZE_BYTES));
                    }
                } finally {
                    if (cursor != null) { try { cursor.close(); } catch (Exception ignored) {} }
                }
                if (status == DownloadManager.STATUS_SUCCESSFUL) {
                    finishWithNotification("下载完成，点击打开千题渡校验并安装", true);
                    return;
                }
                if (status == DownloadManager.STATUS_FAILED) {
                    finishWithNotification("下载失败，点击打开千题渡重试", false);
                    return;
                }
                if (status == -1) {
                    running = false;
                    try { stopForeground(Service.STOP_FOREGROUND_REMOVE); } catch (Exception ignored) {}
                    stopSelf();
                    return;
                }
                if (total <= 0L) {
                    try {
                        SharedPreferences prefs = getSharedPreferences("qiantidu_update", MODE_PRIVATE);
                        long expectedTotal = prefs.getLong("pending_total_bytes", 0L);
                        if (expectedTotal <= 0L) expectedTotal = prefs.getLong("pending_apk_size", 0L);
                        if (expectedTotal > 0L) total = expectedTotal;
                    } catch (Exception ignored) {}
                }
                int percent = -1;
                if (total > 0L) {
                    percent = (int) Math.max(0L, Math.min(100L, downloaded * 100L / total));
                }
                String text;
                if (percent >= 0) text = "正在下载更新 " + percent + "%";
                else if (status == DownloadManager.STATUS_PENDING) text = "正在等待下载…";
                else text = "正在下载更新…";
                String versionName = "";
                try {
                    versionName = getSharedPreferences("qiantidu_update", MODE_PRIVATE).getString("pending_version_name", "");
                } catch (Exception ignored) {}
                String content = (versionName == null || versionName.isEmpty() ? "千题渡" : ("千题渡 " + versionName)) + " · " + text;
                if (percent != lastPercent || !content.equals(lastContent)) {
                    lastPercent = percent;
                    lastContent = content;
                    NotificationManager nm = (NotificationManager) getSystemService(NOTIFICATION_SERVICE);
                    if (nm != null) nm.notify(NOTIFICATION_ID, buildNotification(percent, content, true, false));
                }
                handler.postDelayed(this, 650L);
            } catch (Exception e) {
                handler.postDelayed(this, 1200L);
            }
        }
    };

    @Override
    public void onCreate() {
        super.onCreate();
        handler = new Handler(Looper.getMainLooper());
        downloadManager = (DownloadManager) getSystemService(DOWNLOAD_SERVICE);
        createChannel();
    }

    private void createChannel() {
        try {
            if (Build.VERSION.SDK_INT >= 26) {
                NotificationManager nm = (NotificationManager) getSystemService(NOTIFICATION_SERVICE);
                if (nm != null) {
                    NotificationChannel channel = new NotificationChannel(CHANNEL_ID, "千题渡更新下载", NotificationManager.IMPORTANCE_LOW);
                    channel.setDescription("显示更新包下载进度");
                    channel.setShowBadge(false);
                    channel.enableVibration(false);
                    channel.setSound(null, null);
                    nm.createNotificationChannel(channel);
                }
            }
        } catch (Exception ignored) {}
    }

    @Override
    public int onStartCommand(Intent intent, int flags, int startId) {
        if (intent != null && intent.getBooleanExtra(EXTRA_INTERNAL, false)) {
            return startInternalDownload(intent);
        }
        if (internalRunning) return START_NOT_STICKY;
        if (intent != null) {
            long id = intent.getLongExtra(EXTRA_DOWNLOAD_ID, -1L);
            if (id > 0L) downloadId = id;
        }
        if (downloadId <= 0L) {
            try {
                downloadId = getSharedPreferences("qiantidu_update", MODE_PRIVATE).getLong("pending_download_id", -1L);
            } catch (Exception ignored) {}
        }
        if (downloadId <= 0L || downloadManager == null) {
            stopSelf();
            return START_NOT_STICKY;
        }
        running = true;
        lastPercent = -2;
        lastContent = "";
        Notification notification = buildNotification(-1, "正在准备下载更新…", true, false);
        try {
            if (Build.VERSION.SDK_INT >= 29) {
                startForeground(NOTIFICATION_ID, notification, ServiceInfo.FOREGROUND_SERVICE_TYPE_DATA_SYNC);
            } else {
                startForeground(NOTIFICATION_ID, notification);
            }
        } catch (Exception e) {
            try {
                startForeground(NOTIFICATION_ID, notification);
            } catch (Exception e2) {
                running = false;
                stopSelf();
                return START_NOT_STICKY;
            }
        }
        handler.removeCallbacks(pollRunnable);
        handler.post(pollRunnable);
        return START_STICKY;
    }

    private int startInternalDownload(Intent intent) {
        if (internalRunning) return START_NOT_STICKY;
        ArrayList<String> urls = null;
        try { urls = intent.getStringArrayListExtra(EXTRA_URLS); } catch (Exception ignored) {}
        running = false;
        if (handler != null) handler.removeCallbacks(pollRunnable);
        internalRunning = true;
        internalCancelled = false;
        INTERNAL_ACTIVE = true;
        lastPercent = -2;
        lastContent = "";
        Notification notification = buildNotification(-1, "正在准备下载更新…", true, false);
        try {
            if (Build.VERSION.SDK_INT >= 29) {
                startForeground(NOTIFICATION_ID, notification, ServiceInfo.FOREGROUND_SERVICE_TYPE_DATA_SYNC);
            } else {
                startForeground(NOTIFICATION_ID, notification);
            }
        } catch (Exception e) {
            try {
                startForeground(NOTIFICATION_ID, notification);
            } catch (Exception e2) {
                internalRunning = false;
                INTERNAL_ACTIVE = false;
                try {
                    getSharedPreferences("qiantidu_update", MODE_PRIVATE).edit()
                            .putString("pending_mode", "internal")
                            .putString("pending_download_state", "failed")
                            .putString("pending_download_error", "无法启动前台下载服务")
                            .apply();
                } catch (Exception ignored) {}
                sendInternalDone(false, "无法启动前台下载服务");
                stopSelf();
                return START_NOT_STICKY;
            }
        }
        if (urls == null || urls.isEmpty()) {
            markInternalFailed("没有可用的下载线路");
            return START_NOT_STICKY;
        }
        try {
            SharedPreferences prefs = getSharedPreferences("qiantidu_update", MODE_PRIVATE);
            long knownTotal = prefs.getLong("pending_total_bytes", 0L);
            if (knownTotal <= 0L) knownTotal = prefs.getLong("pending_apk_size", 0L);
            prefs.edit()
                    .putString("pending_mode", "internal")
                    .putString("pending_download_state", "preparing")
                    .putLong("pending_downloaded_bytes", 0L)
                    .putLong("pending_total_bytes", knownTotal)
                    .putString("pending_download_error", "")
                    .apply();
        } catch (Exception ignored) {}
        final ArrayList<String> finalUrls = urls;
        internalThread = new Thread(new Runnable() {
            @Override
            public void run() {
                runInternalDownload(finalUrls);
            }
        }, "qiantidu-update-download");
        internalThread.start();
        return START_NOT_STICKY;
    }

    private void runInternalDownload(ArrayList<String> urls) {
        SharedPreferences prefs = getSharedPreferences("qiantidu_update", MODE_PRIVATE);
        String versionName = prefs.getString("pending_version_name", "");
        long knownTotal = prefs.getLong("pending_total_bytes", 0L);
        if (knownTotal <= 0L) knownTotal = prefs.getLong("pending_apk_size", 0L);
        File apk = MainActivity.updateApkFileFor(this);
        OkHttpClient client = null;
        try { client = MainActivity.updateDownloadClient(); } catch (Throwable ignored) {}
        if (apk == null || client == null) {
            markInternalFailed(apk == null ? "无法创建下载目录" : "网络组件不可用");
            return;
        }
        File part = new File(apk.getParentFile(), "qiantidu-update.part");
        try { if (apk.exists()) apk.delete(); } catch (Exception ignored) {}
        String lastError = "网络下载失败";
        for (int i = 0; i < urls.size(); i++) {
            if (internalCancelled) break;
            final String url = urls.get(i);
            try {
                prefs.edit()
                        .putInt("pending_source_index", i)
                        .putString("pending_download_state", "running")
                        .apply();
                updateInternalNotification(versionName, "正在连接下载线路…", -1);
                if (part.exists()) part.delete();
                Request request = new Request.Builder()
                        .url(url)
                        .header("User-Agent", "Qiantidu/" + BuildConfig.VERSION_NAME)
                        .build();
                Call call = client.newCall(request);
                internalCall = call;
                try (Response response = call.execute()) {
                    if (!response.isSuccessful()) throw new Exception("HTTP " + response.code());
                    ResponseBody body = response.body();
                    if (body == null) throw new Exception("下载内容为空");
                    long total = body.contentLength();
                    if (total <= 0L) total = knownTotal;
                    if (total > 0L) {
                        knownTotal = total;
                        prefs.edit().putLong("pending_total_bytes", total).apply();
                    }
                    final long maxBytes = (knownTotal > 0L)
                            ? Math.min(300L * 1024 * 1024, knownTotal + knownTotal / 5 + 1024 * 1024)
                            : 256L * 1024 * 1024;
                    long downloaded = 0L;
                    long lastPrefsAt = 0L;
                    long lastUiAt = 0L;
                    int lastPct = -2;
                    try (InputStream in = body.byteStream();
                         FileOutputStream out = new FileOutputStream(part)) {
                        byte[] buf = new byte[64 * 1024];
                        while (true) {
                            if (internalCancelled) throw new Exception("下载已取消");
                            int n = in.read(buf);
                            if (n < 0) break;
                            if (n == 0) continue;
                            out.write(buf, 0, n);
                            downloaded += n;
                            if (downloaded > maxBytes) throw new Exception("安装包体积超出预期，已中止下载");
                            long now = System.currentTimeMillis();
                            if (now - lastPrefsAt >= 300L) {
                                lastPrefsAt = now;
                                prefs.edit().putLong("pending_downloaded_bytes", downloaded).apply();
                            }
                            int pct = -1;
                            if (total > 0L) {
                                pct = (int) Math.max(0L, Math.min(100L, downloaded * 100L / total));
                            }
                            if (now - lastUiAt >= 500L || pct != lastPct) {
                                lastUiAt = now;
                                lastPct = pct;
                                updateInternalNotification(versionName,
                                        "正在下载更新" + (pct >= 0 ? " " + pct + "%" : "…"), pct);
                            }
                        }
                        out.flush();
                    }
                    long finalSize = part.length();
                    if (finalSize <= 0L) throw new Exception("下载内容为空");
                    try (FileInputStream check = new FileInputStream(part)) {
                        int b1 = check.read();
                        int b2 = check.read();
                        if (b1 != 'P' || b2 != 'K') throw new Exception("下载内容不是安装包");
                    }
                    if (apk.exists()) apk.delete();
                    if (!part.renameTo(apk)) throw new Exception("无法保存安装包");
                    internalCall = null;
                    internalRunning = false;
                    INTERNAL_ACTIVE = false;
                    prefs.edit()
                            .putString("pending_download_state", "successful")
                            .putLong("pending_downloaded_bytes", finalSize)
                            .putLong("pending_total_bytes", knownTotal > 0L ? knownTotal : finalSize)
                            .putString("pending_download_error", "")
                            .apply();
                    sendInternalDone(true, "");
                    finishWithNotification("下载完成，点击打开千题渡校验并安装", true);
                    return;
                }
            } catch (Exception e) {
                internalCall = null;
                if (internalCancelled) break;
                String em = e.getMessage();
                if (em != null && !em.isEmpty()) lastError = em;
                try { if (part.exists()) part.delete(); } catch (Exception ignored) {}
            } finally {
                internalCall = null;
            }
        }
        if (internalCancelled) {
            internalRunning = false;
            INTERNAL_ACTIVE = false;
            return;
        }
        markInternalFailed(lastError);
    }

    private void updateInternalNotification(String versionName, String text, int percent) {
        String content = (versionName == null || versionName.isEmpty() ? "千题渡" : ("千题渡 " + versionName)) + " · " + text;
        if (percent != lastPercent || !content.equals(lastContent)) {
            lastPercent = percent;
            lastContent = content;
            try {
                NotificationManager nm = (NotificationManager) getSystemService(NOTIFICATION_SERVICE);
                if (nm != null) nm.notify(NOTIFICATION_ID, buildNotification(percent, content, true, false));
            } catch (Exception ignored) {}
        }
    }

    private void sendInternalDone(boolean success, String error) {
        try {
            Intent done = new Intent(ACTION_UPDATE_DONE);
            done.setPackage(getPackageName());
            done.putExtra("success", success);
            done.putExtra("error", error == null ? "" : error);
            sendBroadcast(done);
        } catch (Exception ignored) {}
    }

    private void markInternalFailed(String message) {
        internalRunning = false;
        INTERNAL_ACTIVE = false;
        String msg = message == null || message.isEmpty() ? "下载失败" : message;
        try {
            SharedPreferences prefs = getSharedPreferences("qiantidu_update", MODE_PRIVATE);
            prefs.edit()
                    .putString("pending_mode", "internal")
                    .putString("pending_download_state", "failed")
                    .putString("pending_download_error", msg)
                    .apply();
        } catch (Exception ignored) {}
        sendInternalDone(false, msg);
        finishWithNotification("下载失败，点击打开千题渡重试", false);
    }

    private void finishWithNotification(String text, boolean completed) {
        running = false;
        try {
            NotificationManager nm = (NotificationManager) getSystemService(NOTIFICATION_SERVICE);
            if (nm != null) nm.notify(NOTIFICATION_ID, buildNotification(-1, text, false, completed));
        } catch (Exception ignored) {}
        try { stopForeground(Service.STOP_FOREGROUND_DETACH); } catch (Exception ignored) {}
        stopSelf();
    }

    private PendingIntent openAppIntent() {
        Intent open = new Intent(this, MainActivity.class);
        open.setFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP | Intent.FLAG_ACTIVITY_SINGLE_TOP);
        return PendingIntent.getActivity(this, 0, open,
                PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE);
    }

    private Notification buildNotification(int percent, String text, boolean ongoing, boolean completed) {
        int icon = completed ? android.R.drawable.stat_sys_download_done : android.R.drawable.stat_sys_download;
        Notification.Builder builder = new Notification.Builder(this, CHANNEL_ID)
                .setSmallIcon(icon)
                .setContentTitle("千题渡更新")
                .setContentText(text)
                .setContentIntent(openAppIntent())
                .setAutoCancel(!ongoing)
                .setOnlyAlertOnce(true)
                .setShowWhen(false)
                .setCategory(Notification.CATEGORY_PROGRESS)
                .setOngoing(ongoing);
        if (percent >= 0) builder.setProgress(100, percent, false);
        else if (ongoing) builder.setProgress(0, 0, true);
        return builder.build();
    }

    @Override
    public void onDestroy() {
        running = false;
        if (handler != null) handler.removeCallbacks(pollRunnable);
        if (internalRunning) {
            internalCancelled = true;
            internalRunning = false;
            try { if (internalCall != null) internalCall.cancel(); } catch (Exception ignored) {}
            try { if (internalThread != null) internalThread.interrupt(); } catch (Exception ignored) {}
        }
        INTERNAL_ACTIVE = false;
        super.onDestroy();
    }

    @Override
    public IBinder onBind(Intent intent) {
        return null;
    }
}
EOF

# Build the signed release APK with a pinned Gradle version (AGP 8.5.2 requires Gradle 8.7+).
GRADLE_MIN_VERSION="8.7"
GRADLE_DIST_SHA256="544c35d6bd849ae8a5ed0bcea39ba677dc40f49df7d1835561582da2009b961d"
run_gradle() {
  if [ -x ./gradlew ]; then
    ./gradlew "$@"
    return
  fi
  local gradle_bin=""
  if command -v gradle >/dev/null 2>&1; then
    local cur
    cur="$(gradle --version 2>/dev/null | sed -n 's/^Gradle //p' | head -n 1)"
    if [ -n "$cur" ] && [ "$(printf '%s\n%s\n' "$GRADLE_MIN_VERSION" "$cur" | sort -V | head -n 1)" = "$GRADLE_MIN_VERSION" ]; then
      gradle_bin="gradle"
    fi
  fi
  if [ -z "$gradle_bin" ]; then
    local dir="/tmp/qiantidu-gradle-$GRADLE_MIN_VERSION"
    local marker="$dir/.gradle-bin.sha256"
    if [ ! -x "$dir/gradle-$GRADLE_MIN_VERSION/bin/gradle" ] || [ ! -f "$marker" ] || [ "$(cat "$marker" 2>/dev/null)" != "$GRADLE_DIST_SHA256" ]; then
      echo "Installing Gradle $GRADLE_MIN_VERSION (with SHA-256 verification)..."
      (
        work="$(mktemp -d)" || exit 1
        trap 'rm -rf "$work"' EXIT
        trap 'exit 1' HUP INT TERM
        curl -fsSL --retry 3 "https://services.gradle.org/distributions/gradle-$GRADLE_MIN_VERSION-bin.zip" -o "$work/gradle.zip" || exit 1
        printf '%s  %s\n' "$GRADLE_DIST_SHA256" "$work/gradle.zip" | sha256sum -c - || exit 1
        unzip -q "$work/gradle.zip" -d "$work/unpack" || exit 1
        mkdir -p "$dir" || exit 1
        rm -rf "$dir/gradle-$GRADLE_MIN_VERSION" || exit 1
        mv "$work/unpack/gradle-$GRADLE_MIN_VERSION" "$dir/gradle-$GRADLE_MIN_VERSION" || exit 1
        printf '%s' "$GRADLE_DIST_SHA256" > "$marker" || exit 1
      ) || return 1
    fi
    gradle_bin="$dir/gradle-$GRADLE_MIN_VERSION/bin/gradle"
  fi
  "$gradle_bin" "$@"
}
run_gradle assembleRelease --no-daemon --stacktrace
