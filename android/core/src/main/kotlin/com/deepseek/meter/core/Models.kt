package com.deepseek.meter.core

// MARK: - Баланс (официальный API DeepSeek: GET /user/balance)

data class BalanceInfo(
    val currency: String,
    val totalBalance: String,
    val grantedBalance: String,
    val toppedUpBalance: String
) {
    val total: Double get() = totalBalance.toDoubleOrNull() ?: 0.0
    val granted: Double get() = grantedBalance.toDoubleOrNull() ?: 0.0
    val toppedUp: Double get() = toppedUpBalance.toDoubleOrNull() ?: 0.0
}

data class WalletBalance(val currency: String, val balance: String, val tokenEstimation: String?) {
    val value: Double get() = balance.toDoubleOrNull() ?: 0.0
}

data class UserSummary(
    val normalWallets: List<WalletBalance>,
    val bonusWallets: List<WalletBalance>
)

// MARK: - Статус данных

enum class DataStatus { NOT_LOGGED_IN, LOADING, FRESH, STALE, ERROR, TOKEN_EXPIRED }

fun dataStatus(token: String?, tokenExpired: Boolean, hasData: Boolean, hasError: Boolean): DataStatus {
    if (token.isNullOrEmpty()) return DataStatus.NOT_LOGGED_IN
    if (tokenExpired) return DataStatus.TOKEN_EXPIRED
    if (hasError) return if (hasData) DataStatus.STALE else DataStatus.ERROR
    if (hasData) return DataStatus.FRESH
    return DataStatus.LOADING
}
