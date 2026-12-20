# DeepSeekMeter — русская сборка (форк)

Форк [pppolf/DeepSeekMeter](https://github.com/pppolf/DeepSeekMeter) v0.3.1 с русским интерфейсом
и авторизацией только по официальному API-ключу DeepSeek.

## Что изменено

- **Русский интерфейс** macOS и Android (все строки, ошибки, единицы «млн»/«тыс», даты).
- **Только вход по API-ключу (sk-…)** через официальный `GET https://api.deepseek.com/user/balance`:
  встроенное окно браузера, WebView-логин и веб-сессия `userToken` полностью удалены.
  На macOS ключ вставляется кнопкой «Вставить» из буфера обмена, на Android — через диалог
  «API-ключ DeepSeek».
- Показывается баланс (выбирается валюта с наибольшей суммой); история расходов и токенов
  через публичный API DeepSeek недоступна — вместо неё выводится пояснение.
- **macOS: виджет на рабочем столе** — плавающая карточка с балансом (перетаскивается, позиция
  запоминается). В настройках поповера два независимых переключателя: «Строка» (баланс в строке
  меню) и «Виджет» (на рабочем столе) — можно включить оба или только один.
- Повторная проверка ключа при ошибке, понятные сообщения об ошибках.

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
