import java.util.Properties

plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
    id("org.jetbrains.kotlin.plugin.compose")
    id("com.google.gms.google-services")
    id("com.google.firebase.crashlytics")
}

// Version name/code are kept in sync with the Flutter app's pubspec.yaml so a
// single release bumps both. The Wear versionCode is offset into its own range
// so it never collides with the phone's (Play requires unique version codes
// across all bundles in the same app).
val pubspecText = rootProject.file("../pubspec.yaml").readText()
val pubspecMatch = Regex("""^version:\s*(\d+\.\d+\.\d+)\+(\d+)""", RegexOption.MULTILINE)
    .find(pubspecText)
val appVersionName = pubspecMatch?.groupValues?.get(1) ?: "1.0.0"
val appBuild = pubspecMatch?.groupValues?.get(2)?.toIntOrNull() ?: 1
val wearVersionCode = appBuild + 900_000

// Reuse the phone app's upload keystore so the Wear AAB is signed with the same
// key - required for the Data Layer to work and for Play to accept both bundles
// in one app.
val keystoreProps = Properties().apply {
    val file = rootProject.file("../android/key.properties")
    if (file.exists()) file.inputStream().use { load(it) }
}

android {
    namespace = "com.erlendjohnsen.dgputt.wear"
    compileSdk = 36

    defaultConfig {
        // Must match the installed phone app's applicationId (per flavor) so the
        // Wearable Data Layer delivers messages/data items between the two.
        applicationId = "com.erlendjohnsen.dgputt"
        minSdk = 30
        targetSdk = 36
        versionCode = wearVersionCode
        versionName = appVersionName
    }

    signingConfigs {
        create("release") {
            keystoreProps.getProperty("storeFile")?.let { storeFile = file(it) }
            storePassword = keystoreProps.getProperty("storePassword")
            keyAlias = keystoreProps.getProperty("keyAlias")
            keyPassword = keystoreProps.getProperty("keyPassword")
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName("release")
            // Kept off: the Java-serialized Data Layer payloads use only core JDK
            // types and Compose works without extra R8 tuning.
            isMinifyEnabled = false
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro",
            )
        }
    }

    flavorDimensions += "default"
    productFlavors {
        create("prod") {
            dimension = "default"
        }
        create("dev") {
            dimension = "default"
            applicationIdSuffix = ".dev"
        }
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_11
        targetCompatibility = JavaVersion.VERSION_11
    }

    buildFeatures {
        compose = true
    }

    sourceSets["main"].java.srcDirs("src/main/kotlin")
}

kotlin {
    compilerOptions {
        jvmTarget.set(org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_11)
    }
}

dependencies {
    implementation(platform("androidx.compose:compose-bom:2024.09.03"))
    implementation("androidx.core:core-ktx:1.13.1")
    implementation("androidx.activity:activity-compose:1.9.3")
    implementation("androidx.lifecycle:lifecycle-viewmodel-compose:2.8.7")

    implementation("androidx.compose.ui:ui")
    implementation("androidx.compose.ui:ui-tooling-preview")
    implementation("androidx.compose.material:material-icons-extended")

    // Wear Compose
    implementation("androidx.wear.compose:compose-material:1.4.1")
    implementation("androidx.wear.compose:compose-foundation:1.4.1")
    implementation("androidx.wear.compose:compose-navigation:1.4.1")

    // Wearable Data Layer. Same version the phone gets via the watch_connectivity
    // plugin, so both ends of the link run identical code.
    implementation("com.google.android.gms:play-services-wearable:19.0.0")

    // Crash reporting. Reports land in the phone app's Firebase project, since the
    // applicationId is shared; WearApp tags them so the two can be told apart.
    implementation(platform("com.google.firebase:firebase-bom:33.7.0"))
    implementation("com.google.firebase:firebase-crashlytics")

    debugImplementation("androidx.compose.ui:ui-tooling")

    testImplementation("junit:junit:4.13.2")
}
