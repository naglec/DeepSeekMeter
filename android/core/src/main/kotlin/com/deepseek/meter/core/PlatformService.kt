package com.deepseek.meter.core

import org.json.JSONArray
import org.json.JSONObject
import java.io.IOException
import java.net.HttpURLConnection
import java.net.URL
import java.util.Locale

// MARK: - Ошибки

enum class PlatformErrorKind { EMPTY_TOKEN, NETWORK, HTTP, API, DECODING }

class PlatformException(
    val kind: PlatformErrorKind,
    override val message: String,
    val httpCode: Int? = null,
    val apiCode: Int? = null
) : Exception(message)

data class UserInfo(val email: String, val currency: String)

/**
 * Клиент официального API DeepSeek (api.deepseek.com), авторизация API-ключом sk-…
 * Единственный доступный для мониторинга аккаунта эндпоинт — GET /user/balance.
 */
class PlatformService {

    companion object {
        const val API_BASE_URL = "https://api.deepseek.com"
    }

    fun isApiKey(token: String): Boolean = token.trim().startsWith("sk-")

    /** Проверяет API-ключ запросом баланса. */
    fun fetchCurrentUser(token: String): UserInfo {
        val summary = fetchSummary(token)
        return UserInfo("API-ключ", summary.normalWallets.firstOrNull()?.currency ?: "CNY")
    }

    /** GET https://api.deepseek.com/user/balance */
    fun fetchSummary(token: String): UserSummary {
        if (token.isBlank()) {
            throw PlatformException(PlatformErrorKind.EMPTY_TOKEN, "Сначала укажите API-ключ DeepSeek (sk-…)")
        }
        val conn = URL("$API_BASE_URL/user/balance").openConnection() as HttpURLConnection
        try {
            conn.requestMethod = "GET"
            conn.connectTimeout = 15_000
            conn.readTimeout = 15_000
            conn.setRequestProperty("Authorization", "Bearer $token")
            conn.setRequestProperty("Accept", "application/json")
            val code = conn.responseCode
            val stream = if (code in 200..299) conn.inputStream else conn.errorStream
            val body = stream?.bufferedReader()?.use { it.readText() } ?: ""
            if (code == 401 || code == 403) {
                throw PlatformException(PlatformErrorKind.API, "API-ключ недействителен", apiCode = 401)
            }
            if (code != 200) {
                throw PlatformException(PlatformErrorKind.HTTP, "Ошибка получения баланса (HTTP $code)", httpCode = code)
            }
            val root = try {
                JSONObject(body)
            } catch (e: Exception) {
                throw PlatformException(PlatformErrorKind.DECODING, "Ошибка разбора ответа: ${e.message ?: "JSON"}")
            }
            val arr: JSONArray = root.optJSONArray("balance_infos") ?: JSONArray()
            var bestCurrency: String? = null
            var bestTotal = -1.0
            var bestGranted = "0.00"
            for (i in 0 until arr.length()) {
                val o = arr.optJSONObject(i) ?: continue
                val total = o.optString("total_balance", "0").toDoubleOrNull() ?: 0.0
                if (total > bestTotal) {
                    bestTotal = total
                    bestCurrency = o.optString("currency", "CNY")
                    bestGranted = o.optString("granted_balance", "0.00")
                }
            }
            val currency = bestCurrency
                ?: throw PlatformException(PlatformErrorKind.API, "Данные баланса пусты")
            val totalText = String.format(Locale.US, "%.2f", bestTotal)
            return UserSummary(
                normalWallets = listOf(WalletBalance(currency, totalText, null)),
                bonusWallets = listOf(WalletBalance(currency, bestGranted, null))
            )
        } catch (e: IOException) {
            throw PlatformException(PlatformErrorKind.NETWORK, "Ошибка получения баланса: ${e.message ?: "Ошибка сети"}")
        } finally {
            conn.disconnect()
        }
    }
}
