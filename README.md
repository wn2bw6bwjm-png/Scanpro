# ScanPro
Офлайн-сканер документов в PDF. Версия 0.1.

**Есть:** импорт PDF; редактор страниц (объединение, разделение, порядок, поворот, дубли, удаление, извлечение, сжатие, A4/A5/Letter, экспорт в картинки); сканер (границы, кадрирование, несколько страниц), импорт фото, PDF A4, просмотр, печать, отправка, поиск по названию, сортировка, избранное, вкладки, настройки темы и языка, OCR (RU/EN, на устройстве), поиск по распознанному тексту, PDF с поиском, переименование, удаление, RU/EN, светлая и тёмная темы.

**Также есть:** папки, цвет/серый/ч-б, яркость, контраст, удаление теней, предпросмотр.

**Нет:** Freezed и Drift (файлы и настройки хранятся без базы данных), привязка текста OCR к словам на iOS.

Редактор сохраняет новый файл и не меняет исходный. Страницы превращаются в изображения, поэтому выделяемый текст в PDF теряется.

## Технологии и структура
Flutter, Riverpod, cunning_document_scanner, camera, flutter_tesseract_ocr, pdf, printing.
`lib/core` — PDF, `lib/data` — хранение, `lib/features` — экраны, `lib/l10n` — переводы.

## Запуск
    bash tool/setup_platforms.sh
    flutter pub get
    flutter test
    flutter run

Нужны Android API 24+ или iOS 13+.

## GitHub Actions
Загрузите проект в репозиторий (ветка main), откройте Actions. Артефакт `android` содержит APK и AAB, `ios-unsigned` — неподписанную IPA.

## Подпись
**Android:** создайте keystore (`keytool -genkey -v -keystore key.jks -keyalg RSA -validity 10000 -alias upload`) и добавьте в Settings → Secrets: ANDROID_KEYSTORE_BASE64, ANDROID_KEYSTORE_PASSWORD, ANDROID_KEY_ALIAS, ANDROID_KEY_PASSWORD. Без них сборка подписывается отладочным ключом.

**iOS:** нужен платный Apple Developer. Секреты: APPLE_CERTIFICATE_BASE64 (.p12 Apple Distribution), APPLE_CERTIFICATE_PASSWORD, APPLE_PROVISIONING_PROFILE_BASE64 (профиль App Store), APPLE_TEAM_ID, APPLE_BUNDLE_ID. Запустите workflow «iOS signed» вручную; полученная IPA загружается в TestFlight. Неподписанная IPA на обычный iPhone не ставится.

Секреты не добавляйте в репозиторий.

## Новые функции
Создайте папку в `lib/features`, добавьте строки в оба ARB и тесты в `test/`.
