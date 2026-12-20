package com.deepseek.meter.core

import java.util.Locale

/** Форматирование баланса: от 1000 — 1 знак, иначе 2 знака. */
fun format(value: Double): String {
    return if (value >= 1000) String.format(Locale.US, "%.1f", value)
    else String.format(Locale.US, "%.2f", value)
}

/** Код валюты -> символ. */
fun currencySymbol(code: String): String {
    return when (code.uppercase(Locale.US)) {
        "CNY" -> "¥"
        "USD" -> "$"
        "EUR" -> "€"
        "JPY", "KRW" -> "¥"
        "HKD" -> "HK$"
        "GBP" -> "£"
        else -> code
    }
}
