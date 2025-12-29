plugins {
    id("com.android.application")
    id("kotlin-android")
    // التأكد من تطبيق إضافة فلاتر بشكل صحيح
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.example.almarri_app"
    // نستخدم إصدارات محددة بدلاً من القيم التلقائية لضمان استقرار البناء
    compileSdk = 36 
    ndkVersion = flutter.ndkVersion

    compileOptions {
        // نستخدم VERSION_11 أو VERSION_17 حسب المثبت في جهازك، يفضل 17 حالياً
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = "17"
    }

    defaultConfig {
        applicationId = "com.example.almarri_app"
        // رفع الـ minSdk لضمان عمل المكتبات الحديثة
        minSdk = flutter.minSdkVersion 
        targetSdk = 36
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName("debug")
        }
    }
}

flutter {
    source = "../.."
}
