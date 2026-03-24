package com.example.kisisel_kasa

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.assist.AssistStructure
import android.content.Context
import android.content.Intent
import android.os.Build
import android.service.autofill.AutofillService
import android.service.autofill.Dataset
import android.service.autofill.FillCallback
import android.service.autofill.FillContext
import android.service.autofill.FillRequest
import android.service.autofill.FillResponse
import android.service.autofill.SaveCallback
import android.service.autofill.SaveInfo
import android.service.autofill.SaveRequest
import android.text.InputType
import android.view.View
import android.view.autofill.AutofillId
import android.view.autofill.AutofillValue
import android.widget.RemoteViews
import androidx.annotation.RequiresApi
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import java.security.SecureRandom
import org.json.JSONArray
import org.json.JSONObject

@RequiresApi(Build.VERSION_CODES.O)
class TasarimPassAutofillService : AutofillService() {
  private companion object {
    const val PREFS_NAME = "FlutterSharedPreferences"
    const val KEY_CACHE = "flutter.autofill_cache_v1"
    const val KEY_PENDING = "flutter.autofill_pending_save_v1"
    const val MAX_CACHE_ITEMS = 200
    const val MAX_PENDING_ITEMS = 50
    const val MAX_GENERATED_SUGGESTIONS = 3
    const val CHANNEL_ID_CAPTURE = "tasarimpass_autofill_capture"
    const val CHANNEL_NAME_CAPTURE = "Autofill Kayit Istekleri"
    const val ACTION_APPROVE_CAPTURE =
      AutofillCaptureActionReceiver.ACTION_APPROVE_CAPTURE
    const val ACTION_REJECT_CAPTURE =
      AutofillCaptureActionReceiver.ACTION_REJECT_CAPTURE
    const val EXTRA_PAYLOAD = AutofillCaptureActionReceiver.EXTRA_PAYLOAD
    const val EXTRA_NOTIFICATION_ID =
      AutofillCaptureActionReceiver.EXTRA_NOTIFICATION_ID
    const val PASSWORD_CHARSET =
      "ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz23456789!@#\$%^&*()-_=+"
    val GENERIC_PACKAGE_TOKENS = setOf(
      "com",
      "android",
      "app",
      "mobile",
      "global",
      "official",
      "client",
      "prod",
      "release",
      "debug",
      "tr",
      "net",
      "org"
    )
    
    // Bilinen uygulama paketleri ve domain eşleştirmeleri
    val KNOWN_PACKAGES = mapOf(
      "com.instagram.android" to "instagram.com",
      "com.facebook.katana" to "facebook.com",
      "com.facebook.orca" to "facebook.com",
      "com.twitter.android" to "twitter.com",  // X (eski Twitter)
      "com.zhiliaoapp.musically" to "tiktok.com",
      "com.google.android.youtube" to "youtube.com",
      "com.google.android.gm" to "gmail.com",
      "com.whatsapp" to "whatsapp.com",
      "com.spotify.music" to "spotify.com",
      "com.netflix.mediaclient" to "netflix.com",
      "com.discord" to "discord.com",
      "com.linkedin.android" to "linkedin.com",
      "com.github.android" to "github.com",
      "com.reddit.frontpage" to "reddit.com",
      "com.amazon.mShop.android.shopping" to "amazon.com",
      "com.microsoft.office.outlook" to "outlook.com",
      "com.google.android.apps.maps" to "google.com",
      "com.android.chrome" to "",
      "com.opera.browser" to "",
      "org.mozilla.firefox" to "",
      "com.brave.browser" to ""
    )
    
    // Domain alias'leri (birden fazla domain aynı site için)
    val DOMAIN_ALIASES = mapOf(
      "x.com" to "twitter.com",
      "twitter.com" to "twitter.com",
      "mobile.twitter.com" to "twitter.com"
    )
  }
  private val secureRandom = SecureRandom()

  private data class CacheEntry(
    val title: String,
    val username: String,
    val password: String,
    val domain: String,
  )

  private data class TextCandidate(
    val autofillId: AutofillId,
    val inputType: Int,
    val combinedText: String,
    val value: String,
  )

  private data class ParsedStructure(
    val usernameIds: MutableList<AutofillId> = mutableListOf(),
    val passwordIds: MutableList<AutofillId> = mutableListOf(),
    val textCandidates: MutableList<TextCandidate> = mutableListOf(),
    var targetDomain: String = "",
    var targetPackage: String = "",
    var capturedUsername: String = "",
    var capturedPassword: String = "",
    var titleHint: String = "",
  )

  override fun onFillRequest(
    request: FillRequest,
    cancellationSignal: android.os.CancellationSignal,
    callback: FillCallback
  ) {
    val fillContexts = request.fillContexts
    if (fillContexts.isEmpty()) {
      android.util.Log.d("TasarimPassAF", "onFillRequest: fillContexts empty")
      callback.onSuccess(null)
      return
    }

    val structure = fillContexts.last().structure
    val parsed = parseStructure(structure)
    val usernameIds = parsed.usernameIds.distinct()
    val passwordIds = parsed.passwordIds.distinct()

    android.util.Log.d("TasarimPassAF", "onFillRequest: pkg=${parsed.targetPackage}, domain=${parsed.targetDomain}, userIds=${usernameIds.size}, passIds=${passwordIds.size}")

    if (usernameIds.isEmpty() && passwordIds.isEmpty()) {
      android.util.Log.d("TasarimPassAF", "onFillRequest: No autofill fields found")
      callback.onSuccess(null)
      return
    }

    val responseBuilder = FillResponse.Builder()
    val requiredIds = mutableListOf<AutofillId>()
    val optionalIds = mutableListOf<AutofillId>()
    var saveType = 0

    // Save prompt'u daha güvenilir tetiklemek için password alanını required yap,
    // username alanını optional olarak ekle.
    if (passwordIds.isNotEmpty()) {
      saveType = saveType or SaveInfo.SAVE_DATA_TYPE_PASSWORD
      requiredIds.addAll(passwordIds)
    }
    if (usernameIds.isNotEmpty()) {
      saveType = saveType or SaveInfo.SAVE_DATA_TYPE_USERNAME
      if (requiredIds.isEmpty()) {
        requiredIds.addAll(usernameIds)
      } else {
        optionalIds.addAll(usernameIds)
      }
    }

    if (requiredIds.isNotEmpty()) {
      val saveBuilder = SaveInfo.Builder(saveType, requiredIds.toTypedArray())
        .setFlags(SaveInfo.FLAG_SAVE_ON_ALL_VIEWS_INVISIBLE)
      if (optionalIds.isNotEmpty()) {
        saveBuilder.setOptionalIds(optionalIds.toTypedArray())
      }
      responseBuilder.setSaveInfo(saveBuilder.build())
    }

    val cache = loadCacheEntries()
    val candidates = filterEntries(cache, parsed.targetDomain, parsed.targetPackage).take(12)
    var hasDataset = false
    for (entry in candidates) {
      val presentation = buildDatasetPresentation(entry)
      val datasetBuilder = Dataset.Builder(presentation)
      if (usernameIds.isNotEmpty() && entry.username.isNotEmpty()) {
        for (id in usernameIds) {
          datasetBuilder.setValue(id, AutofillValue.forText(entry.username))
        }
      }
      if (passwordIds.isNotEmpty()) {
        for (id in passwordIds) {
          datasetBuilder.setValue(id, AutofillValue.forText(entry.password))
        }
      }
      responseBuilder.addDataset(datasetBuilder.build())
      hasDataset = true
    }
    if (passwordIds.isNotEmpty()) {
      for (suggested in generatePasswordSuggestions()) {
        val presentation = buildGeneratedPasswordPresentation(suggested)
        val datasetBuilder = Dataset.Builder(presentation)
        for (id in passwordIds) {
          datasetBuilder.setValue(id, AutofillValue.forText(suggested))
        }
        responseBuilder.addDataset(datasetBuilder.build())
        hasDataset = true
      }
    }

    if (!hasDataset && requiredIds.isEmpty()) {
      callback.onSuccess(null)
      return
    }

    callback.onSuccess(responseBuilder.build())
  }

  override fun onSaveRequest(request: SaveRequest, callback: SaveCallback) {
    val fillContexts = request.fillContexts
    if (fillContexts.isEmpty()) {
      callback.onSuccess()
      return
    }

    val structure = fillContexts.last().structure
    val parsed = parseStructure(structure)
    val username = parsed.capturedUsername.trim()
    val password = parsed.capturedPassword
    
    android.util.Log.d("TasarimPassAF", "onSaveRequest: pkg=${parsed.targetPackage}, user=${username.take(3)}***, passLen=${password.length}")
    
    if (password.isEmpty()) {
      android.util.Log.d("TasarimPassAF", "Boş password, kaydedilmiyor")
      callback.onSuccess()
      return
    }

    val domain = parsed.targetDomain.trim()
    val title = when {
      parsed.titleHint.trim().isNotEmpty() -> parsed.titleHint.trim()
      domain.isNotEmpty() -> toDisplayTitle(domain)
      parsed.targetPackage.isNotEmpty() -> parsed.targetPackage.substringAfterLast('.')
      else -> "Yeni Kayit"
    }

    android.util.Log.d("TasarimPassAF", "Kaydediliyor: title=$title, domain=$domain")

    val captureId = System.currentTimeMillis()
    val payload = JSONObject().apply {
      put("id", captureId)
      put("title", title)
      put("username", username)
      put("password", password)
      put("domain", domain)
      put("sourcePackage", parsed.targetPackage)
      put("capturedAt", captureId)
      put("approved", false)
    }

    storePendingCapture(payload)
    val askedWithNotification = showCaptureApprovalNotification(payload)
    if (!askedWithNotification) {
      android.util.Log.d("TasarimPassAF", "Bildirim yok, pending'e eklendi")
    } else {
      android.util.Log.d("TasarimPassAF", "Kullanici onayi icin bildirim gosterildi")
    }

    callback.onSuccess()
  }

  private fun showCaptureApprovalNotification(payload: JSONObject): Boolean {
    return try {
      ensureCaptureChannel()
      val manager = NotificationManagerCompat.from(this)
      if (!manager.areNotificationsEnabled()) {
        return false
      }
      val notificationId =
        ((System.currentTimeMillis() % Int.MAX_VALUE).toInt()).coerceAtLeast(1000)

      val approveIntent = Intent(this, AutofillCaptureActionReceiver::class.java).apply {
        action = ACTION_APPROVE_CAPTURE
        putExtra(EXTRA_PAYLOAD, payload.toString())
        putExtra(EXTRA_NOTIFICATION_ID, notificationId)
      }
      val rejectIntent = Intent(this, AutofillCaptureActionReceiver::class.java).apply {
        action = ACTION_REJECT_CAPTURE
        putExtra(EXTRA_PAYLOAD, payload.toString())
        putExtra(EXTRA_NOTIFICATION_ID, notificationId)
      }

      val flags = PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
      val approvePending = PendingIntent.getBroadcast(
        this,
        notificationId,
        approveIntent,
        flags
      )
      val rejectPending = PendingIntent.getBroadcast(
        this,
        notificationId + 1,
        rejectIntent,
        flags
      )

      val openIntent = packageManager.getLaunchIntentForPackage(packageName)?.apply {
        addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
      }
      val openPending = openIntent?.let {
        PendingIntent.getActivity(this, notificationId + 2, it, flags)
      }

      val title = payload.optString("title", "Yeni Kayit")
      val username = payload.optString("username", "").trim()
      val appText = if (username.isNotEmpty()) {
        "$title • $username hesabini TasarimPass'e ekleyelim mi?"
      } else {
        "$title hesabini TasarimPass'e ekleyelim mi?"
      }

      val builder = NotificationCompat.Builder(this, CHANNEL_ID_CAPTURE)
        .setSmallIcon(R.mipmap.ic_launcher)
        .setContentTitle("TasarimPass")
        .setContentText(appText)
        .setStyle(NotificationCompat.BigTextStyle().bigText(appText))
        .setPriority(NotificationCompat.PRIORITY_HIGH)
        .setAutoCancel(true)
        .addAction(0, "Ekle", approvePending)
        .addAction(0, "Yok Say", rejectPending)

      if (openPending != null) {
        builder.setContentIntent(openPending)
      }

      manager.notify(notificationId, builder.build())
      true
    } catch (_: Throwable) {
      false
    }
  }

  private fun ensureCaptureChannel() {
    if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
    val manager = getSystemService(NotificationManager::class.java) ?: return
    val existing = manager.getNotificationChannel(CHANNEL_ID_CAPTURE)
    if (existing != null) return

    val channel = NotificationChannel(
      CHANNEL_ID_CAPTURE,
      CHANNEL_NAME_CAPTURE,
      NotificationManager.IMPORTANCE_HIGH
    ).apply {
      description = "Diger uygulamalardan yakalanan yeni giris kayitlari"
    }
    manager.createNotificationChannel(channel)
  }

  private fun parseStructure(structure: AssistStructure): ParsedStructure {
    val packageName = structure.activityComponent?.packageName?.lowercase() ?: ""
    val parsed = ParsedStructure(targetPackage = packageName)
    
    // Bilinen paket için domain ata
    if (parsed.targetDomain.isEmpty() && KNOWN_PACKAGES.containsKey(packageName)) {
      parsed.targetDomain = KNOWN_PACKAGES[packageName] ?: ""
    }
    
    // WebView/Chrome için web domain kontrolü
    if (packageName.contains("chrome") || packageName.contains("browser")) {
      val windowCount = structure.windowNodeCount
      for (i in 0 until windowCount) {
        val windowNode = structure.getWindowNodeAt(i)
        val webDomain = windowNode.rootViewNode.webDomain
        if (!webDomain.isNullOrEmpty()) {
          parsed.targetDomain = normalizeDomain(webDomain)
          break
        }
      }
    }
    
    val windowCount = structure.windowNodeCount
    for (i in 0 until windowCount) {
      val windowNode = structure.getWindowNodeAt(i)
      traverseNode(windowNode.rootViewNode, parsed)
    }
    
    // Web domain boşsa ve bilinen paketse domain ata
    if (parsed.targetDomain.isEmpty()) {
      val knownDomain = KNOWN_PACKAGES[packageName]
      if (!knownDomain.isNullOrEmpty()) {
        parsed.targetDomain = knownDomain
      }
    }

    applyFallbackFieldHeuristics(parsed)
    return parsed
  }

  private fun traverseNode(node: AssistStructure.ViewNode, parsed: ParsedStructure) {
    val fieldHints = (node.autofillHints ?: emptyArray())
      .map { it.lowercase() }
      .toSet()
    val idEntry = (node.idEntry ?: "").lowercase()
    val hint = (node.hint ?: "").lowercase()
    val text = (node.text?.toString() ?: "").lowercase()
    val className = (node.className ?: "").lowercase()
    val contentDescription = (node.contentDescription?.toString() ?: "").lowercase()
    val htmlBlob = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
      node.htmlInfo?.attributes
        ?.joinToString(" ") { attr ->
          "${attr.first?.lowercase().orEmpty()}:${attr.second?.lowercase().orEmpty()}"
        }
        .orEmpty()
    } else {
      ""
    }
    val combined = "$idEntry $hint $text $className $contentDescription $htmlBlob"
    val value = node.autofillValue
    val rawText = if (value != null && value.isText) {
      value.textValue?.toString()?.trim().orEmpty()
    } else {
      ""
    }

    val isPasswordField = isPasswordField(node.inputType, fieldHints, combined)
    val isUsernameField = isUsernameField(fieldHints, combined)
    val isTextCandidate = isLikelyTextCandidate(node, className, fieldHints)

    val autofillId = node.autofillId
    if (autofillId != null) {
      if (isUsernameField) parsed.usernameIds.add(autofillId)
      if (isPasswordField) parsed.passwordIds.add(autofillId)
      if (isTextCandidate) {
        parsed.textCandidates.add(
          TextCandidate(
            autofillId = autofillId,
            inputType = node.inputType,
            combinedText = combined,
            value = rawText
          )
        )
      }
    }

    if (parsed.targetDomain.isEmpty()) {
      val domain = normalizeDomain(node.webDomain ?: "")
      if (domain.isNotEmpty()) {
        parsed.targetDomain = domain
      }
    }

    if (parsed.titleHint.isEmpty()) {
      if (hint.isNotEmpty()) {
        parsed.titleHint = hint
      } else if (idEntry.isNotEmpty()) {
        parsed.titleHint = idEntry
      }
    }

    if (rawText.isNotEmpty()) {
      if (isUsernameField && parsed.capturedUsername.isEmpty()) {
        parsed.capturedUsername = rawText
      }
      if (isPasswordField && parsed.capturedPassword.isEmpty()) {
        parsed.capturedPassword = rawText
      }
    }

    val childCount = node.childCount
    for (i in 0 until childCount) {
      traverseNode(node.getChildAt(i), parsed)
    }
  }

  private fun applyFallbackFieldHeuristics(parsed: ParsedStructure) {
    if (parsed.textCandidates.isEmpty()) return
    val candidates = parsed.textCandidates.distinctBy { it.autofillId }
    if (candidates.isEmpty()) return

    val passwordIds = parsed.passwordIds.toMutableSet()
    val usernameIds = parsed.usernameIds.toMutableSet()

    if (passwordIds.isEmpty()) {
      val fallbackPassword = candidates.lastOrNull { candidate ->
        isPasswordField(candidate.inputType, emptySet(), candidate.combinedText)
      } ?: candidates.lastOrNull()
      if (fallbackPassword != null) {
        parsed.passwordIds.add(fallbackPassword.autofillId)
        passwordIds.add(fallbackPassword.autofillId)
      }
    }

    if (usernameIds.isEmpty()) {
      val notPassword = candidates.filter { candidate -> candidate.autofillId !in passwordIds }
      val fallbackUsername = notPassword.firstOrNull { candidate ->
        looksLikeUsernameValue(candidate.value)
      } ?: notPassword.firstOrNull { candidate ->
        isUsernameField(emptySet(), candidate.combinedText)
      } ?: notPassword.firstOrNull()
      if (fallbackUsername != null) {
        parsed.usernameIds.add(fallbackUsername.autofillId)
        usernameIds.add(fallbackUsername.autofillId)
      }
    }

    if (parsed.capturedPassword.isEmpty()) {
      val fallbackPasswordValue = candidates.firstOrNull { candidate ->
        candidate.autofillId in passwordIds && candidate.value.isNotEmpty()
      }?.value ?: candidates.lastOrNull { candidate ->
        candidate.value.isNotEmpty()
      }?.value
      if (!fallbackPasswordValue.isNullOrEmpty()) {
        parsed.capturedPassword = fallbackPasswordValue
      }
    }

    if (parsed.capturedUsername.isEmpty()) {
      val fallbackUsernameValue = candidates.firstOrNull { candidate ->
        candidate.autofillId in usernameIds && candidate.value.isNotEmpty()
      }?.value ?: candidates.firstOrNull { candidate ->
        candidate.autofillId !in passwordIds && looksLikeUsernameValue(candidate.value)
      }?.value
      if (!fallbackUsernameValue.isNullOrEmpty()) {
        parsed.capturedUsername = fallbackUsernameValue
      }
    }
  }

  private fun isLikelyTextCandidate(
    node: AssistStructure.ViewNode,
    className: String,
    hints: Set<String>,
  ): Boolean {
    if (node.autofillType == View.AUTOFILL_TYPE_TEXT) return true
    if (hints.isNotEmpty()) return true
    if (
      className.contains("edittext") ||
      className.contains("textfield") ||
      className.contains("textinput") ||
      className.contains("autocompletetextview")
    ) {
      return true
    }
    val klass = node.inputType and InputType.TYPE_MASK_CLASS
    return klass == InputType.TYPE_CLASS_TEXT || klass == InputType.TYPE_CLASS_NUMBER
  }

  private fun looksLikeUsernameValue(raw: String): Boolean {
    val value = raw.trim()
    if (value.isEmpty()) return false
    if (value.contains(' ')) return false
    if (value.contains('@')) return true
    if (Regex("^\\+?[0-9]{6,15}$").matches(value)) return true
    return value.length in 3..64
  }

  private fun isPasswordField(
    inputType: Int,
    hints: Set<String>,
    combinedText: String
  ): Boolean {
    val passwordHints = setOf(
      "password", "newpassword", "new_password", "passcode",
      "currentpassword", "current_password", "oldpassword", "old_password"
    )
    if (hints.any { hint -> passwordHints.any { hint.contains(it) } }) {
      return true
    }
    
    val passwordKeywords = setOf(
      "password", "pass code", "passcode", "sifre", "\u015fifre",
      "parola", "pwd", "pass", "secret", "gizli", "key"
    )
    
    if (passwordKeywords.any { combinedText.contains(it) }) {
      return true
    }

    val klass = inputType and InputType.TYPE_MASK_CLASS
    val variation = inputType and InputType.TYPE_MASK_VARIATION
    val isTextOrNumberClass =
      klass == InputType.TYPE_CLASS_TEXT || klass == InputType.TYPE_CLASS_NUMBER
    if (!isTextOrNumberClass && inputType != 0) return false

    return variation == InputType.TYPE_TEXT_VARIATION_PASSWORD ||
        variation == InputType.TYPE_TEXT_VARIATION_WEB_PASSWORD ||
        variation == InputType.TYPE_TEXT_VARIATION_VISIBLE_PASSWORD ||
        variation == InputType.TYPE_NUMBER_VARIATION_PASSWORD
  }

  private fun isUsernameField(hints: Set<String>, combinedText: String): Boolean {
    val usernameHints = setOf(
      "username", "email", "login", "account", "phone", 
      "userid", "user_id", "user_name", "user_name",
      "e-mail", "mail", "tel", "mobile", "identifier", "handle",
      "screen_name", "screenname"
    )
    if (hints.any { hint -> usernameHints.any { hint.contains(it) } }) {
      return true
    }
    
    val usernameKeywords = setOf(
      "username", "user name", "email", "e-mail", "mail",
      "login", "account", "telefon", "phone", "kullanici",
      "kullan\u0131c\u0131", "eposta", "e-posta", "cep",
      "mobil", "tel", "kadi", "kad\u0131", "identifier",
      "kullanici adi", "kullan\u0131c\u0131 ad\u0131", "handle",
      "phone or email", "email or phone"
    )
    
    return usernameKeywords.any { combinedText.contains(it) }
  }

  private fun loadCacheEntries(): List<CacheEntry> {
    val prefs = getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
    val raw = prefs.getString(KEY_CACHE, "") ?: ""
    if (raw.trim().isEmpty()) return emptyList()
    return try {
      val arr = JSONArray(raw)
      val out = mutableListOf<CacheEntry>()
      for (i in 0 until arr.length()) {
        val item = arr.optJSONObject(i) ?: continue
        val title = item.optString("title", "").trim()
        val username = item.optString("username", "").trim()
        val password = item.optString("password", "")
        val domain = normalizeDomain(item.optString("domain", ""))
        if (password.isEmpty()) continue
        out.add(
          CacheEntry(
            title = if (title.isNotEmpty()) title else "Kayit",
            username = username,
            password = password,
            domain = domain
          )
        )
      }
      out
    } catch (_: Throwable) {
      emptyList()
    }
  }

  // Domain bazlı indexleme için cache
  private var cachedEntriesByDomain: Map<String, List<CacheEntry>>? = null
  private var lastCacheLoadTime: Long = 0
  
  private fun buildDomainIndex(entries: List<CacheEntry>): Map<String, List<CacheEntry>> {
    val index = mutableMapOf<String, MutableList<CacheEntry>>()
    for (entry in entries) {
      val domainKey = entry.domain.lowercase()
      if (domainKey.isNotEmpty()) {
        index.getOrPut(domainKey) { mutableListOf() }.add(entry)
        // Alt domainleri de indexle (örn: m.facebook.com -> facebook.com)
        val parts = domainKey.split('.')
        if (parts.size > 2) {
          val parentDomain = parts.takeLast(2).joinToString(".")
          index.getOrPut(parentDomain) { mutableListOf() }.add(entry)
        }
      }
    }
    return index
  }

  private fun filterEntries(
    entries: List<CacheEntry>,
    targetDomain: String,
    targetPackage: String
  ): List<CacheEntry> {
    if (entries.isEmpty()) return emptyList()

    val normalizedDomain = normalizeDomain(targetDomain)
    
    // Domain indexini kullan (cache'li)
    val index = cachedEntriesByDomain ?: buildDomainIndex(entries).also {
      cachedEntriesByDomain = it
      lastCacheLoadTime = System.currentTimeMillis()
    }
    
    // Önce domain ile ara (çok hızlı - O(1))
    if (normalizedDomain.isNotEmpty()) {
      val domainMatches = index[normalizedDomain.lowercase()]
      if (!domainMatches.isNullOrEmpty()) return domainMatches
      
      // Parent domain dene
      val parts = normalizedDomain.split('.')
      if (parts.size > 2) {
        val parentDomain = parts.takeLast(2).joinToString(".")
        val parentMatches = index[parentDomain]
        if (!parentMatches.isNullOrEmpty()) return parentMatches
      }
    }
    
    // Bilinen paketler için özel eşleştirme
    if (KNOWN_PACKAGES.containsKey(targetPackage)) {
      val knownDomain = KNOWN_PACKAGES[targetPackage]
      if (!knownDomain.isNullOrEmpty()) {
        val knownMatches = index[knownDomain.lowercase()]
        if (!knownMatches.isNullOrEmpty()) return knownMatches
      }
    }

    // Son çare: paket tokenları ile ara
    val packageTokens = extractPackageTokens(targetPackage)
    if (packageTokens.isNotEmpty()) {
      val byPackage = entries.filter { e ->
        entryMatchesPackage(e, packageTokens)
      }
      if (byPackage.isNotEmpty()) return byPackage
    }
    
    // Son çare: en son kullanılanlar
    return entries.take(3)
  }
  
  private fun invalidateCache() {
    cachedEntriesByDomain = null
    lastCacheLoadTime = 0
  }

  private fun buildDatasetPresentation(entry: CacheEntry): RemoteViews {
    val displayTitle = entry.title.take(20)
    val displayUsername = if (entry.username.isNotEmpty()) {
      entry.username.take(28)
    } else {
      "Kullan\u0131c\u0131 ad\u0131 yok"
    }
    
    return RemoteViews(packageName, R.layout.autofill_dataset_item).apply {
      // Siyah logo
      setImageViewResource(R.id.autofill_icon, R.drawable.ic_autofill_logo)
      setTextViewText(R.id.autofill_brand, "TasarimPass")
      setTextViewText(R.id.autofill_username, displayUsername)
      setTextViewText(R.id.autofill_password, "\uD83D\uDD11 Kay\u0131tl\u0131 \u015Eifre")
      // Renkler - Siyah brand
      setTextColor(R.id.autofill_brand, 0xFF000000.toInt())  // Siyah
      setTextColor(R.id.autofill_username, 0xFF111827.toInt()) // Koyu gri
      setTextColor(R.id.autofill_password, 0xFF6B7280.toInt()) // Gri
    }
  }

  private fun buildGeneratedPasswordPresentation(password: String): RemoteViews {
    return RemoteViews(packageName, R.layout.autofill_dataset_item).apply {
      setImageViewResource(R.id.autofill_icon, R.drawable.ic_autofill_logo)
      setTextViewText(R.id.autofill_brand, "TasarimPass")
      setTextViewText(R.id.autofill_username, "Yeni \u015eifre \u00f6nerisi")
      setTextViewText(R.id.autofill_password, "\u2728 G\u00fc\u00e7l\u00fc \u015fifre olu\u015ftur")
      // Renkler - Siyah brand
      setTextColor(R.id.autofill_brand, 0xFF000000.toInt())  // Siyah
      setTextColor(R.id.autofill_username, 0xFF059669.toInt()) // Yeşil
      setTextColor(R.id.autofill_password, 0xFF6B7280.toInt()) // Gri
    }
  }

  private fun generatePasswordSuggestions(): List<String> {
    val lengths = listOf(14, 18, 22)
    val out = mutableListOf<String>()
    for (length in lengths) {
      if (out.size >= MAX_GENERATED_SUGGESTIONS) break
      out.add(generateStrongPassword(length))
    }
    return out
  }

  private fun generateStrongPassword(length: Int): String {
    val size = length.coerceIn(10, 64)
    val chars = PASSWORD_CHARSET
    val sb = StringBuilder(size)
    repeat(size) {
      val idx = secureRandom.nextInt(chars.length)
      sb.append(chars[idx])
    }
    return sb.toString()
  }

  private fun domainMatches(entryDomainRaw: String, targetDomainRaw: String): Boolean {
    val entryDomain = normalizeDomain(entryDomainRaw)
    val targetDomain = normalizeDomain(targetDomainRaw)
    if (entryDomain.isEmpty() || targetDomain.isEmpty()) return false
    if (entryDomain == targetDomain) return true
    if (targetDomain.endsWith(".$entryDomain")) return true
    if (entryDomain.endsWith(".$targetDomain")) return true
    return false
  }

  private fun extractPackageTokens(targetPackage: String): Set<String> {
    val normalized = targetPackage.trim().lowercase()
    if (normalized.isEmpty()) return emptySet()
    return normalized
      .split('.')
      .map { it.trim() }
      .filter { it.length >= 3 && it !in GENERIC_PACKAGE_TOKENS }
      .toSet()
  }

  private fun entryMatchesPackage(entry: CacheEntry, packageTokens: Set<String>): Boolean {
    if (packageTokens.isEmpty()) return false
    val normalizedTitle = entry.title.lowercase()
    val normalizedDomain = entry.domain.lowercase()
    val domainBase = normalizedDomain.substringBefore('.')
    val blob = "$normalizedTitle $normalizedDomain"
    for (token in packageTokens) {
      if (domainBase == token) return true
      if (normalizedTitle.contains(token) || normalizedDomain.contains(token)) return true
      val tokenRegex = Regex("(^|[^a-z0-9])${Regex.escape(token)}([^a-z0-9]|$)")
      if (tokenRegex.containsMatchIn(blob)) {
        return true
      }
    }
    return false
  }

  private fun storePendingCapture(payload: JSONObject) {
    val prefs = getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
    val arr = readJsonArray(prefs.getString(KEY_PENDING, ""))
    android.util.Log.d("TasarimPassAF", "storePendingCapture: title=${payload.optString("title")}, pendingCount=${arr.length()}")
    if (!containsSameCredential(arr, payload)) {
      arr.put(payload)
      android.util.Log.d("TasarimPassAF", "storePendingCapture: Yeni kayit eklendi, id=${payload.optLong("id")}")
    } else {
      android.util.Log.d("TasarimPassAF", "storePendingCapture: Ayni kayit zaten var, atlandi")
    }
    trimArrayStart(arr, MAX_PENDING_ITEMS)
    prefs.edit().putString(KEY_PENDING, arr.toString()).apply()
    android.util.Log.d("TasarimPassAF", "storePendingCapture: Kaydedildi, toplam=${arr.length()}")
  }

  private fun upsertCacheEntry(payload: JSONObject) {
    val prefs = getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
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
      // Cache'i temizle - yeni kayıt eklendi
      invalidateCache()
    }
    trimArrayStart(arr, MAX_CACHE_ITEMS)
    prefs.edit().putString(KEY_CACHE, arr.toString()).apply()
  }

  private fun containsSameCredential(arr: JSONArray, candidate: JSONObject): Boolean {
    val candidateUser = candidate.optString("username", "").trim().lowercase()
    val candidatePass = candidate.optString("password", "")
    val candidateDomain = normalizeDomain(candidate.optString("domain", ""))
    val candidateTitle = candidate.optString("title", "").trim().lowercase()
    if (candidatePass.isEmpty()) return true

    for (i in 0 until arr.length()) {
      val row = arr.optJSONObject(i) ?: continue
      val user = row.optString("username", "").trim().lowercase()
      val pass = row.optString("password", "")
      val domain = normalizeDomain(row.optString("domain", ""))
      val title = row.optString("title", "").trim().lowercase()
      if (pass != candidatePass) {
        continue
      }

      if (candidateUser.isNotEmpty()) {
        if (user == candidateUser && domain == candidateDomain) {
          return true
        }
      } else {
        val sameDomain = candidateDomain.isNotEmpty() && domain == candidateDomain
        val sameTitle = candidateTitle.isNotEmpty() && title == candidateTitle
        if (sameDomain || sameTitle) {
          return true
        }
      }
    }
    return false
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

  private fun toDisplayTitle(domain: String): String {
    val base = normalizeDomain(domain).substringBefore('.')
    if (base.isBlank()) return "Yeni Kayit"
    return base.replace('-', ' ').split(' ').filter { it.isNotBlank() }.joinToString(" ") {
      it.replaceFirstChar { c -> c.uppercase() }
    }
  }
}
