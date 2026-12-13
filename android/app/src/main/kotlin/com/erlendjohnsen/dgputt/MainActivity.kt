package com.erlendjohnsen.dgputt

import android.os.Bundle
import androidx.core.view.WindowCompat
import com.erlendjohnsen.dgputt.measure.MeasureArModule
import com.erlendjohnsen.dgputt.measure.MeasurePermissionBridge
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity: FlutterActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        WindowCompat.setDecorFitsSystemWindows(window, false)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MeasureArModule.register(this, flutterEngine)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        // The Measure AR view's camera permission round trip; platform
        // views cannot receive this callback themselves.
        if (MeasurePermissionBridge.onRequestPermissionsResult(requestCode, grantResults)) {
            return
        }
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
    }
}
