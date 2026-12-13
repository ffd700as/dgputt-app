package com.erlendjohnsen.dgputt.wear

import android.app.Application
import android.util.Log
import com.google.firebase.crashlytics.FirebaseCrashlytics

/**
 * The watch app shares the phone app's applicationId - required for the Wearable
 * Data Layer - so its crash reports land in the same Firebase app. Tag them on
 * startup to keep the two form factors apart in Crashlytics.
 */
class WearApp : Application() {
    override fun onCreate() {
        super.onCreate()
        // Crash reporting must never be the thing that crashes the app.
        runCatching {
            FirebaseCrashlytics.getInstance().setCustomKey("form_factor", "wear")
        }.onFailure { Log.w(TAG, "Crashlytics unavailable", it) }
    }

    private companion object {
        const val TAG = "WearApp"
    }
}
