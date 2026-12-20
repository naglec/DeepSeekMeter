package com.deepseek.meter.app

import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.NavigationBar
import androidx.compose.material3.NavigationBarItem
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.input.PasswordVisualTransformation

/// 根界面：主页 + 设置 两个 Tab（对齐 iOS 两 Tab 结构）+ 登录全屏页
@Composable
fun DeepSeekMeterApp(controller: AppController) {
    val state = controller.state
    var selectedTab by rememberSaveable { mutableIntStateOf(0) }
    var showLogin by remember { mutableStateOf(false) }

    if (showLogin) {
        var token by remember { mutableStateOf("") }
        AlertDialog(
            onDismissRequest = { showLogin = false },
            title = { Text("API-ключ DeepSeek") },
            text = {
                OutlinedTextField(
                    value = token,
                    onValueChange = { token = it },
                    label = { Text("API-ключ (sk-…)") },
                    singleLine = true,
                    visualTransformation = PasswordVisualTransformation(),
                    keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Password),
                    modifier = Modifier.fillMaxWidth()
                )
            },
            confirmButton = {
                Button(onClick = {
                    controller.saveToken(token) { ok -> if (ok) showLogin = false }
                }) { Text("Сохранить") }
            },
            dismissButton = {
                TextButton(onClick = { showLogin = false }) { Text("Отмена") }
            }
        )
    }

    Scaffold(
        bottomBar = {
            NavigationBar {
                NavigationBarItem(
                    selected = selectedTab == 0,
                    onClick = { selectedTab = 0 },
                    icon = { Text("🏠") },
                    label = { Text("Главная") }
                )
                NavigationBarItem(
                    selected = selectedTab == 1,
                    onClick = { selectedTab = 1 },
                    icon = { Text("⚙️") },
                    label = { Text("Настройки") }
                )
            }
        }
    ) { padding ->
        Box(Modifier.fillMaxSize().padding(padding)) {
            if (selectedTab == 0) {
                HomeScreen(state = state, controller = controller, onLogin = { showLogin = true })
            } else {
                SettingsScreen(state = state, controller = controller, onLogin = { showLogin = true })
            }
        }
    }
}
