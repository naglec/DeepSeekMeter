package com.deepseek.meter.core

import org.junit.Assert.assertEquals
import org.junit.Test

/**
 * 后台刷新错误决策测试（对齐 Issue #13 验收清单）：
 * NETWORK→RETRY；EMPTY_TOKEN / TokenExpired(40002,40003) / HTTP / API / DECODING→COMPLETE。
 */
class BackgroundRefreshDecisionTest {

    @Test
    fun noErrorCompletes() {
        assertEquals(RefreshDecision.COMPLETE, BackgroundRefreshDecision.decide(null))
    }

    @Test
    fun networkErrorRetries() {
        val e = PlatformException(PlatformErrorKind.NETWORK, "Ошибка получения расхода: таймаут")
        assertEquals(RefreshDecision.RETRY, BackgroundRefreshDecision.decide(e))
    }

    @Test
    fun emptyTokenCompletes() {
        val e = PlatformException(PlatformErrorKind.EMPTY_TOKEN, "Сначала укажите токен платформы в настройках")
        assertEquals(RefreshDecision.COMPLETE, BackgroundRefreshDecision.decide(e))
    }

    @Test
    fun tokenExpiredCompletes() {
        val e40002 = PlatformException(PlatformErrorKind.API, "Токен платформы недействителен или истёк", apiCode = 40002)
        val e40003 = PlatformException(PlatformErrorKind.API, "Токен платформы недействителен или истёк", apiCode = 40003)
        assertEquals(RefreshDecision.COMPLETE, BackgroundRefreshDecision.decide(e40002))
        assertEquals(RefreshDecision.COMPLETE, BackgroundRefreshDecision.decide(e40003))
    }

    @Test
    fun httpErrorCompletes() {
        val e = PlatformException(PlatformErrorKind.HTTP, "Ошибка получения расхода (HTTP 500)", httpCode = 500)
        assertEquals(RefreshDecision.COMPLETE, BackgroundRefreshDecision.decide(e))
    }

    @Test
    fun apiErrorCompletes() {
        val e = PlatformException(PlatformErrorKind.API, "Ошибка API платформы (10001): пример", apiCode = 10001)
        assertEquals(RefreshDecision.COMPLETE, BackgroundRefreshDecision.decide(e))
    }

    @Test
    fun decodingErrorCompletes() {
        val e = PlatformException(PlatformErrorKind.DECODING, "Ошибка разбора расхода: ошибка JSON")
        assertEquals(RefreshDecision.COMPLETE, BackgroundRefreshDecision.decide(e))
    }
}
