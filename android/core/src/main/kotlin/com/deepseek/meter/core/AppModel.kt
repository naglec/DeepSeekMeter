package com.deepseek.meter.core

/**
 * Состояние приложения: баланс по официальному API-ключу DeepSeek.
 * Синхронный вызов; планирование потоков — на стороне App-слоя.
 */
class AppModel(
    private val platformService: PlatformService = PlatformService(),
    val tokenStore: TokenStore,
    val onStateChanged: ((State) -> Unit)? = null
) {
    companion object {
        val INTERVAL_OPTIONS = listOf(15L, 30L, 60L, 300L, 600L)
    }

    data class State(
        val token: String?,
        val lastBalance: BalanceInfo?,
        val lastUpdate: Long?,
        val lastError: String?,
        val fetching: Boolean,
        val currency: String,
        val userName: String?
    ) {
        val status: DataStatus
            get() = dataStatus(token, false, lastBalance != null, lastError != null)
    }

    var state: State
        private set

    init {
        state = State(
            token = tokenStore.loadToken(),
            lastBalance = null,
            lastUpdate = null,
            lastError = null,
            fetching = false,
            currency = "CNY",
            userName = null
        )
        onStateChanged?.invoke(state)
    }

    private fun publish(newState: State) {
        state = newState
        onStateChanged?.invoke(newState)
    }

    /** Обновить баланс (кнопка/таймер). */
    fun refresh() {
        if (state.fetching) return
        publish(state.copy(fetching = true))
        try {
            fetchBalance()
        } finally {
            publish(state.copy(fetching = false))
        }
    }

    /** Сохраняет API-ключ и сразу проверяет его балансом. */
    fun savePlatformToken(newToken: String): Boolean {
        val trimmed = newToken.trim()
        if (trimmed.isEmpty()) {
            publish(state.copy(lastError = "Сначала укажите API-ключ DeepSeek (sk-…)"))
            return false
        }
        if (!platformService.isApiKey(trimmed)) {
            publish(state.copy(lastError = "Нужен API-ключ DeepSeek (sk-…). Вход через браузер и userToken не поддерживаются."))
            return false
        }
        return try {
            val user = platformService.fetchCurrentUser(trimmed)
            tokenStore.saveToken(trimmed)
            publish(state.copy(token = trimmed, userName = user.email, currency = user.currency, lastError = null))
            fetchBalance()
            state.lastError == null
        } catch (e: PlatformException) {
            publish(state.copy(lastError = e.message))
            false
        }
    }

    fun clearPlatformToken() {
        tokenStore.clearToken()
        publish(
            State(
                token = null, lastBalance = null, lastUpdate = null, lastError = null,
                fetching = false, currency = "CNY", userName = null
            )
        )
    }

    private fun fetchBalance() {
        val token = state.token
        if (token.isNullOrEmpty()) {
            publish(state.copy(lastBalance = null))
            return
        }
        try {
            val summary = platformService.fetchSummary(token)
            val wallet = summary.normalWallets.firstOrNull()
            if (wallet == null) {
                publish(state.copy(lastBalance = null, lastError = "Данные баланса пусты"))
                return
            }
            val bonus = summary.bonusWallets.firstOrNull()?.value ?: 0.0
            publish(
                state.copy(
                    lastBalance = BalanceInfo(
                        wallet.currency, wallet.balance, bonus.toString(),
                        maxOf(0.0, wallet.value - bonus).toString()
                    ),
                    currency = wallet.currency,
                    lastUpdate = System.currentTimeMillis(),
                    lastError = null
                )
            )
        } catch (e: PlatformException) {
            publish(state.copy(lastError = e.message))
        }
    }
}
