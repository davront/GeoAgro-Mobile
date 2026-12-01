package uz.geoagro.mobile

import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity: FlutterFragmentActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Скачанный APK обновления — это наш пакет? Подпись того же пакета
        // сверяет сам установщик Android (иначе INSTALL_FAILED_UPDATE_INCOMPATIBLE).
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "uz.geoagro.mobile/apk")
            .setMethodCallHandler { call, result ->
                if (call.method == "isOwnPackage") {
                    val path = call.arguments as? String
                    @Suppress("DEPRECATION")
                    val info = path?.let { packageManager.getPackageArchiveInfo(it, 0) }
                    // null — APK не разобрался (часть прошивок): решает Dart.
                    result.success(info?.let { it.packageName == packageName })
                } else {
                    result.notImplemented()
                }
            }
    }
}
