# DeepSeekMeter — русская сборка (форк)

Форк [pppolf/DeepSeekMeter](https://github.com/pppolf/DeepSeekMeter) v0.3.1 с русским интерфейсом,
поддержкой AWS WAF и входом по токену.

## Что изменено

- **Русский интерфейс** macOS и Android (все строки, ошибки, единицы «млн»/«тыс», даты).
- **Обход AWS WAF challenge** (HTTP 202): приложение сохраняет cookie `aws-waf-token`
  из встроенного WebView и передаёт его в запросах к API платформы.
  - macOS: при истечении cookie (≈4 дня) challenge решается автоматически в скрытом WKWebView.
  - Android: cookie сохраняется из WebView при входе.
- **Вход по токену на macOS**: кнопка «Токен» в поповере — вставьте значение `userToken`
  из `localStorage` на `platform.deepseek.com`
  (DevTools → Application → Local Storage → `userToken` → поле `value`).
  На Android ручной ввод токена был и раньше («Ввести токен вручную»).
- **Режим API-ключа (sk-…)**: официальный API DeepSeek (`/user/balance`) принимает API-ключ
  и отдаёт надёжный баланс без входа в веб-сессию. История расходов/токенов через публичный
  API недоступна — в этом режиме приложение показывает баланс и пояснение.
- Повторная проверка токена при неудаче (раньше вход мог застрять на «Ожидание входа…»).

## Сборка

macOS:

```bash
swift build -c release
bash Scripts/build-app.sh release
```

Android:

```bash
cd android
./gradlew :core:test :app:assembleRelease
```

## Установка

- macOS: замените бинарник в `DeepSeekMeter.app/Contents/MacOS/DeepSeekMeter` и переподпишите
  `codesign --force --sign - DeepSeekMeter.app`.
- Android: `adb install app/build/outputs/apk/release/app-release.apk`.

Лицензия — MIT, как в оригинальном репозитории.
