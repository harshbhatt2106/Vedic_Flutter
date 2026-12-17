package com.vedicvivah.app

import android.content.pm.ApplicationInfo
import android.os.Bundle
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity

class MainActivity : FlutterActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        // Blocks screenshots, screen recording and the recent-apps thumbnail,
        // matching the old (MAUI) app's behavior for this screen full of
        // private member photos and contact details. Skipped on a debug build
        // only - FLAG_DEBUGGABLE is false once the app is actually signed for
        // release, so this never weakens the real, distributed app; it just
        // lets a debug build capture a screenshot of a crash/error screen for
        // a bug report.
        val isDebugBuild = (applicationInfo.flags and ApplicationInfo.FLAG_DEBUGGABLE) != 0
        if (!isDebugBuild) {
            window.setFlags(WindowManager.LayoutParams.FLAG_SECURE, WindowManager.LayoutParams.FLAG_SECURE)
        }
        super.onCreate(savedInstanceState)
    }
}
