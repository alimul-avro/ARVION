package com.arvion.arvion

import android.content.Context
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {
    /** The engine can go on without this window, for local sync. */
    override fun provideFlutterEngine(context: Context): FlutterEngine = AppEngine.get(context)

    override fun onStart() {
        super.onStart()
        AppEngine.visible = true
    }

    override fun onStop() {
        super.onStop()
        if (AppEngine.window === this) AppEngine.visible = false
    }

    override fun onDestroy() {
        super.onDestroy()
        // A newer window may have taken over already.
        if (AppEngine.window === this) {
            AppEngine.window = null
            if (!isChangingConfigurations) AppEngine.release(applicationContext)
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        AppEngine.window = this
        AppUpdates.attach(this, flutterEngine)
    }
}
