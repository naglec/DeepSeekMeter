# DeepSeekMeter — русская сборка для macOS и Android

Форк [pppolf/DeepSeekMeter](https://github.com/pppolf/DeepSeekMeter) v0.3.1 с русским интерфейсом
и авторизацией только по официальному API-ключу DeepSeek.

## Скриншоты (macOS)

| Поповер в строке меню | Виджет на рабочем столе |
| :---: | :---: |
| ![Поповер](docs/screenshots/popover.png) | ![Виджет](docs/screenshots/widget.png) |

## Возможности

- **Русский интерфейс** macOS и Android: все подписи, ошибки, единицы и даты.
- **Только вход по API-ключу DeepSeek (`sk-…`)** через официальный эндпоинт
  `GET https://api.deepseek.com/user/balance`. Встроенное окно браузера, WebView-логин,
  веб-сессия `userToken` и обход WAF полностью удалены.
  - macOS: кнопка «Вставить» читает ключ из буфера обмена (Cmd+V в menu-bar приложении
    без меню Edit может не работать).
  - Android: диалог «API-ключ DeepSeek».
- **Только баланс**: официальный API DeepSeek отдаёт по API-ключу лишь баланс
  (общий, бонусный и пополненный). История расходов, токенов и графики удалены из кода —
  эти данные доступны только приватным эндпоинтам веб-платформы с сессией `userToken`.
- **macOS: виджет на рабочем столе** — компактная плавающая карточка с балансом, статусом
  и временем обновления. Размер подстраивается под содержимое, карточка перетаскивается
  мышью за любую область, позиция запоминается, есть кнопка «✕» для закрытия без строки
  состояния. В настройках поповера — бегунок прозрачности (35–100%).
- **Режимы отображения**: в поповере два независимых переключателя — «Строка»
  (баланс в строке меню) и «Виджет» (на рабочем столе). Можно включить оба или только один;
  иконка в строке меню остаётся всегда для доступа к настройкам.
- **Кнопки macOS**: «Выйти» — удалить сохранённый ключ; «Закрыть» — завершить приложение.
- **Android**: уведомления о низком балансе, фоновое обновление, автозапуск не требуется.
- Повторная проверка ключа при ошибке, понятные сообщения об ошибках.

## Скачать

Готовые сборки — в разделе [Releases](https://github.com/naglec/DeepSeekMeter/releases/tag/v0.3.1-ru):

| Платформа | Файл |
| :--- | :--- |
| macOS 14+ | [DeepSeekMeter-0.3.1-ru-macOS.zip](https://github.com/naglec/DeepSeekMeter/releases/download/v0.3.1-ru/DeepSeekMeter-0.3.1-ru-macOS.zip) |
| Android 8.0+ | [DeepSeekMeter-0.3.1-ru-android.apk](https://github.com/naglec/DeepSeekMeter/releases/download/v0.3.1-ru/DeepSeekMeter-0.3.1-ru-android.apk) |
| Контрольные суммы | [SHA256SUMS.txt](https://github.com/naglec/DeepSeekMeter/releases/download/v0.3.1-ru/SHA256SUMS.txt) |

## Установка

### macOS

1. Скачайте `DeepSeekMeter-0.3.1-ru-macOS.zip` и распакуйте.
2. Перетащите `DeepSeekMeter.app` в `/Applications`.
3. При первом запуске: правый клик → «Открыть» (сборка подписана ad-hoc).
4. Иконка в строке меню → «Ввести ключ» → «Вставить» → «Сохранить».

API-ключ создаётся в [DeepSeek Platform](https://platform.deepseek.com/) → API keys.

### Android

Скачайте `DeepSeekMeter-0.3.1-ru-android.apk` и установите вручную либо:

```bash
adb install DeepSeekMeter-0.3.1-ru-android.apk
```

## Сборка из исходников

macOS (достаточно Command Line Tools):

```bash
swift build -c release
bash Scripts/build-app.sh release
```

Android (нужны JDK 17 и Android SDK):

```bash
cd android
./gradlew :core:test :app:assembleRelease
```

## Структура изменений

- `Sources/DeepSeekMeter/` — macOS: русский UI, клиент официального API (`PlatformService`),
  плавающий виджет (`DesktopWidgetController`), настройки отображения (`SettingsStore`).
- `android/` — Android: русский Compose-интерфейс, клиент официального API, уведомления.
- `docs/screenshots/` — скриншоты macOS-версии.

## Ограничения

- Публичный API DeepSeek не предоставляет историю расходов и токенов по API-ключу —
  только баланс.
- Системный виджет WidgetKit (Центр уведомлений) не входит в сборку: для него нужны
  Xcode и подпись с App Group; вместо него используется плавающий виджет внутри приложения.

## Лицензия

MIT, как в оригинальном репозитории.
