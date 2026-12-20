package com.deepseek.meter.app

import android.content.Context
import android.webkit.CookieManager
import com.deepseek.meter.core.PlatformWaf

/** Хранит aws-waf-token из WebView и передаёт его в :core для API-запросов. */
object WafCookie {
    private const val PREFS = "deepseek_meter_settings"
    private const val KEY = "wafCookieHeader"
    private const val PLATFORM_URL = "https://platform.deepseek.com"

    fun load(context: Context) {
        val saved = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getString(KEY, null)
        if (!saved.isNullOrBlank()) PlatformWaf.cookieHeader = saved
    }

    /** Вызывать на главном потоке после загрузки страницы DeepSeek в WebView. */
    fun capture(context: Context) {
        val raw = CookieManager.getInstance().getCookie(PLATFORM_URL) ?: return
        val header = extract(raw) ?: return
        if (header == PlatformWaf.cookieHeader) return
        PlatformWaf.cookieHeader = header
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit().putString(KEY, header).apply()
    }

    private fun extract(cookieHeader: String): String? {
        return cookieHeader.split(';')
            .map { it.trim() }
            .firstOrNull { it.startsWith("aws-waf-token=") && it.length > "aws-waf-token=".length }
    }
}
