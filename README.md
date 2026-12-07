# LifeVault

A private, offline Android app for notes, tasks, expenses and an encrypted personal vault. All data stays on your device.

**[⬇ Download LifeVault.apk](https://github.com/saadshah2033-cyber/LifeVault-App/releases/latest)** (Android 7.0+)

## Features

- **Notes**: create, edit, pin, categorize, search and sort.
- **Tasks**: priorities, due dates, overdue and due-today views, filters.
- **Expenses**: income and expenses, balance, monthly budget, spending by category (PKR by default).
- **Vault**: PIN-protected, AES-256-GCM encrypted entries, optional fingerprint unlock, auto-lock.
- **Settings**: light/dark/system theme, currency, app lock, backup and restore (vault stays encrypted in backups).

## Install

Download the APK from [Releases](https://github.com/saadshah2033-cyber/LifeVault-App/releases), open it on your phone and allow installing from unknown sources when asked.

## Build from source

Requires Flutter 3.50+.

```powershell
flutter pub get
flutter run
flutter build apk --release
```
