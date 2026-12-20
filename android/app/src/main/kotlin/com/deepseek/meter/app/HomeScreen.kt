package com.deepseek.meter.app

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Button
import androidx.compose.material3.Card
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.deepseek.meter.core.AppModel
import com.deepseek.meter.core.DataStatus
import com.deepseek.meter.core.currencySymbol
import com.deepseek.meter.core.format
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

/** Главный экран: только баланс по официальному API-ключу DeepSeek. */
@Composable
fun HomeScreen(state: AppModel.State, controller: AppController, onLogin: () -> Unit) {
    Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(16.dp)) {
        when (state.status) {
            DataStatus.NOT_LOGGED_IN -> LoginCard(onLogin)
            else -> {
                StatusRow(state, controller)
                Spacer(Modifier.height(12.dp))
                BalanceHero(state)
                Spacer(Modifier.height(16.dp))
                NoteCard()
                state.lastError?.let { error ->
                    Spacer(Modifier.height(12.dp))
                    Text("⚠ $error", color = MaterialTheme.colorScheme.error, fontSize = 12.sp)
                }
            }
        }
        Spacer(Modifier.height(16.dp))
        Text(
            "Данные получены с официального API DeepSeek (api.deepseek.com) с использованием вашего API-ключа",
            style = MaterialTheme.typography.labelSmall,
            color = MaterialTheme.colorScheme.outline,
            modifier = Modifier.align(Alignment.CenterHorizontally)
        )
    }
}

@Composable
private fun StatusRow(state: AppModel.State, controller: AppController) {
    Row(verticalAlignment = Alignment.CenterVertically) {
        StatusPill(state)
        Spacer(Modifier.weight(1f))
        val updateText = state.lastUpdate?.let { "Обновлено " + timeText(it) } ?: ""
        Text(updateText, style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.outline)
        Spacer(Modifier.width(8.dp))
        TextButton(onClick = { controller.refresh() }) {
            if (state.fetching) {
                CircularProgressIndicator(Modifier.height(14.dp).width(14.dp), strokeWidth = 2.dp)
            } else {
                Text("↻")
            }
        }
    }
}

@Composable
private fun StatusPill(state: AppModel.State) {
    val (color, text) = when (state.status) {
        DataStatus.FRESH -> Color(0xFF2E7D32) to "ОК"
        DataStatus.STALE -> Color(0xFFB26A00) to "Данные устарели"
        DataStatus.ERROR -> Color(0xFFC62828) to "Ошибка"
        DataStatus.TOKEN_EXPIRED -> Color(0xFFC62828) to "Ключ недействителен"
        DataStatus.LOADING -> Color(0xFF757575) to "Загрузка"
        DataStatus.NOT_LOGGED_IN -> Color(0xFF757575) to "Нет ключа"
    }
    Row(
        verticalAlignment = Alignment.CenterVertically,
        modifier = Modifier.background(color.copy(alpha = 0.14f), RoundedCornerShape(50))
            .padding(horizontal = 10.dp, vertical = 4.dp)
    ) {
        Box(Modifier.height(8.dp).width(8.dp).background(color, RoundedCornerShape(50)))
        Spacer(Modifier.width(5.dp))
        Text(text, style = MaterialTheme.typography.labelSmall)
    }
}

@Composable
private fun BalanceHero(state: AppModel.State) {
    val total = state.lastBalance?.total ?: 0.0
    val gradient = when {
        total < 1 -> listOf(Color(0xFFD94D38), Color(0xFF8C1410))
        total < 10 -> listOf(Color(0xFFFA9E33), Color(0xFFD15205))
        else -> listOf(BrandBlueLight, BrandBlueDark)
    }
    Card(shape = RoundedCornerShape(24.dp), modifier = Modifier.fillMaxWidth()) {
        Column(Modifier.background(Brush.linearGradient(gradient)).padding(20.dp)) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Text("Баланс аккаунта", color = Color.White, fontWeight = FontWeight.SemiBold)
                Spacer(Modifier.weight(1f))
                Text(
                    state.currency,
                    color = Color.White,
                    style = MaterialTheme.typography.labelSmall,
                    modifier = Modifier.background(Color.White.copy(alpha = 0.22f), RoundedCornerShape(50))
                        .padding(horizontal = 10.dp, vertical = 4.dp)
                )
            }
            Spacer(Modifier.height(10.dp))
            Text(
                currencySymbol(state.currency) + " " + format(total),
                color = Color.White,
                fontSize = 42.sp,
                fontWeight = FontWeight.Bold
            )
            Spacer(Modifier.height(10.dp))
            Row {
                HeroMiniStat("Бонусный", state.lastBalance?.granted, state.currency)
                Spacer(Modifier.width(24.dp))
                HeroMiniStat("Пополненный", state.lastBalance?.toppedUp, state.currency)
            }
        }
    }
}

@Composable
private fun HeroMiniStat(title: String, value: Double?, currency: String) {
    Column {
        Text(title, color = Color.White.copy(alpha = 0.8f), style = MaterialTheme.typography.labelSmall)
        Text(
            value?.let { currencySymbol(currency) + format(it) } ?: "—",
            color = Color.White,
            fontWeight = FontWeight.SemiBold
        )
    }
}

@Composable
private fun NoteCard() {
    Card(shape = RoundedCornerShape(20.dp), modifier = Modifier.fillMaxWidth()) {
        Row(Modifier.padding(16.dp), verticalAlignment = Alignment.CenterVertically) {
            Text(
                "Официальный API DeepSeek предоставляет только баланс.",
                style = MaterialTheme.typography.bodySmall,
                color = MaterialTheme.colorScheme.outline
            )
        }
    }
}

@Composable
private fun LoginCard(onLogin: () -> Unit) {
    Card(shape = RoundedCornerShape(20.dp), modifier = Modifier.fillMaxWidth()) {
        Column(Modifier.fillMaxWidth().padding(24.dp), horizontalAlignment = Alignment.CenterHorizontally) {
            Text("🐳", fontSize = 40.sp)
            Spacer(Modifier.height(8.dp))
            Text("Введите API-ключ DeepSeek (sk-…), чтобы видеть баланс", fontWeight = FontWeight.SemiBold)
            Spacer(Modifier.height(4.dp))
            Text(
                "Ключ создаётся в DeepSeek Platform → API keys; данные — с официального api.deepseek.com",
                style = MaterialTheme.typography.bodySmall,
                color = MaterialTheme.colorScheme.outline
            )
            Spacer(Modifier.height(12.dp))
            Button(onClick = onLogin) { Text("Ввести API-ключ") }
        }
    }
}

private fun timeText(ms: Long): String =
    SimpleDateFormat("HH:mm", Locale.US).format(Date(ms))
