package com.example.kisisel_kasa

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import androidx.core.app.NotificationManagerCompat
import org.json.JSONArray
import org.json.JSONObject

class AutofillCaptureActionReceiver : BroadcastReceiver() {
  companion object {
    const val ACTION_APPROVE_CAPTURE = "com.example.kisisel_kasa.autofill.APPROVE_CAPTURE"
    const val ACTION_REJECT_CAPTURE = "com.example.kisisel_kasa.autofill.REJECT_CAPTURE"
    const val EXTRA_PAYLOAD = "payload"
    const val EXTRA_NOTIFICATION_ID = "notification_id"

    private const val PREFS_NAME = "FlutterSharedPreferences"
    private const val KEY_CACHE = "flutter.autofill_cache_v1"
    private const val KEY_PENDING = "flutter.autofill_pending_save_v1"
    private const val MAX_CACHE_ITEMS = 200
    private const val MAX_PENDING_ITEMS = 50
  }

  override fun onReceive(context: Context, intent: Intent) {
    val action = intent.action ?: return
    val notificationId = intent.getIntExtra(EXTRA_NOTIFICATION_ID, -1)
    if (notificationId >= 0) {
      NotificationManagerCompat.from(context).cancel(notificationId)
    }
    val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
    val payloadRaw = intent.getStringExtra(EXTRA_PAYLOAD)
    val payload = payloadRaw?.let { raw ->
      try {
        JSONObject(raw)
      } catch (_: Throwable) {
        null
      }
    }

    when (action) {
      ACTION_APPROVE_CAPTURE -> {
        val validPayload = payload ?: return
        val password = validPayload.optString("password", "")
        if (password.isEmpty()) return

        validPayload.put("approved", true)
        upsertPendingCapture(prefs, validPayload)
        upsertCacheEntry(prefs, validPayload)
      }
      ACTION_REJECT_CAPTURE -> {
        if (payload != null) {
          removePendingCapture(prefs, payload)
        }
      }
      else -> return
    }
  }

  private fun upsertPendingCapture(
    prefs: android.content.SharedPreferences,
    payload: JSONObject,
  ) {
    val arr = readJsonArray(prefs.getString(KEY_PENDING, ""))
    removeMatchingCredential(arr, payload)
    arr.put(payload)
    trimArrayStart(arr, MAX_PENDING_ITEMS)
    prefs.edit().putString(KEY_PENDING, arr.toString()).apply()
  }

  private fun removePendingCapture(
    prefs: android.content.SharedPreferences,
    payload: JSONObject,
  ) {
    val arr = readJsonArray(prefs.getString(KEY_PENDING, ""))
    val changed = removeMatchingCredential(arr, payload)
    if (changed) {
      prefs.edit().putString(KEY_PENDING, arr.toString()).apply()
    }
  }

  private fun upsertCacheEntry(
    prefs: android.content.SharedPreferences,
    payload: JSONObject,
  ) {
    val arr = readJsonArray(prefs.getString(KEY_CACHE, ""))
    if (!containsSameCredential(arr, payload)) {
      val row = JSONObject().apply {
        put("title", payload.optString("title", "Kayit"))
        put("username", payload.optString("username", ""))
        put("password", payload.optString("password", ""))
        put("domain", normalizeDomain(payload.optString("domain", "")))
      }
      if (row.optString("password").isNotEmpty()) {
        arr.put(row)
      }
    }
    trimArrayStart(arr, MAX_CACHE_ITEMS)
    prefs.edit().putString(KEY_CACHE, arr.toString()).apply()
  }

  private fun containsSameCredential(arr: JSONArray, candidate: JSONObject): Boolean {
    val candidatePass = candidate.optString("password", "")
    if (candidatePass.isEmpty()) return true

    for (i in 0 until arr.length()) {
      val row = arr.optJSONObject(i) ?: continue
      if (isSameCredential(row, candidate)) return true
    }
    return false
  }

  private fun removeMatchingCredential(arr: JSONArray, candidate: JSONObject): Boolean {
    var removed = false
    for (i in arr.length() - 1 downTo 0) {
      val row = arr.optJSONObject(i) ?: continue
      if (isSameCredential(row, candidate)) {
        arr.remove(i)
        removed = true
      }
    }
    return removed
  }

  private fun isSameCredential(row: JSONObject, candidate: JSONObject): Boolean {
    val candidateUser = candidate.optString("username", "").trim().lowercase()
    val candidatePass = candidate.optString("password", "")
    val candidateDomain = normalizeDomain(candidate.optString("domain", ""))
    val candidateTitle = candidate.optString("title", "").trim().lowercase()
    if (candidatePass.isEmpty()) return false

    val user = row.optString("username", "").trim().lowercase()
    val pass = row.optString("password", "")
    val domain = normalizeDomain(row.optString("domain", ""))
    val title = row.optString("title", "").trim().lowercase()
    if (pass != candidatePass) return false

    return if (candidateUser.isNotEmpty()) {
      user == candidateUser && domain == candidateDomain
    } else {
      val sameDomain = candidateDomain.isNotEmpty() && domain == candidateDomain
      val sameTitle = candidateTitle.isNotEmpty() && title == candidateTitle
      sameDomain || sameTitle
    }
  }

  private fun readJsonArray(raw: String?): JSONArray {
    if (raw == null || raw.trim().isEmpty()) return JSONArray()
    return try {
      JSONArray(raw)
    } catch (_: Throwable) {
      JSONArray()
    }
  }

  private fun trimArrayStart(arr: JSONArray, maxSize: Int) {
    while (arr.length() > maxSize) {
      arr.remove(0)
    }
  }

  private fun normalizeDomain(value: String): String {
    var out = value.trim().lowercase()
    if (out.isEmpty()) return ""
    if (out.contains("://")) {
      out = try {
        val uri = android.net.Uri.parse(out)
        uri.host?.lowercase().orEmpty()
      } catch (_: Throwable) {
        out
      }
    }
    out = out.substringBefore('/').substringBefore('?').substringBefore('#')
    if (out.startsWith("www.")) out = out.substring(4)
    out = out.replace(Regex("[^a-z0-9.-]"), "")
    out = out.trim('.')
    if (out.isEmpty()) return ""
    if (!out.contains('.')) out = "$out.com"
    return out
  }
}
