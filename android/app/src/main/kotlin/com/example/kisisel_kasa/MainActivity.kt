package com.example.kisisel_kasa

import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import android.view.autofill.AutofillManager
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterFragmentActivity() {
  override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
    super.configureFlutterEngine(flutterEngine)
    MethodChannel(
      flutterEngine.dartExecutor.binaryMessenger,
      "tasarimpass/autofill"
    ).setMethodCallHandler { call, result ->
      when (call.method) {
        "openAutofillSettings" -> {
          openAutofillSettings()
          result.success(true)
        }

        "isAutofillServiceEnabled" -> {
          result.success(isAutofillServiceEnabled())
        }

        else -> result.notImplemented()
      }
    }
  }

  private fun openAutofillSettings() {
    val intent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
      Intent(Settings.ACTION_REQUEST_SET_AUTOFILL_SERVICE).apply {
        data = Uri.parse("package:$packageName")
        addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
      }
    } else {
      Intent(Settings.ACTION_SETTINGS).apply {
        addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
      }
    }
    startActivity(intent)
  }

  private fun isAutofillServiceEnabled(): Boolean {
    if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return false
    val manager = getSystemService(AutofillManager::class.java) ?: return false
    return manager.hasEnabledAutofillServices()
  }
}
