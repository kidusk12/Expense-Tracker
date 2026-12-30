# Expense Tracker

An offline Android app, built with Flutter, that turns bank and mobile money SMS into a picture of your spending. It supports CBE, Telebirr, M-Pesa and Dashen Bank.

<p>
  <img src="screenshots/splash.gif" width="200" alt="Liquid fill loading animation">
  <img src="screenshots/lock.png" width="200" alt="App lock">
  <img src="screenshots/summary.png" width="200" alt="Weekly summary">
</p>
<p>
  <img src="screenshots/history.png" width="200" alt="Transaction history">
  <img src="screenshots/accounts.png" width="200" alt="Accounts with hidden balances">
  <img src="screenshots/plan.png" width="200" alt="Weekly budgets">
</p>

## Features

- Imports past SMS and picks up new ones
- Detects transfers between your own accounts
- Daily, weekly and monthly summaries with charts
- Editable categories, weekly budgets and planned payments
- Search, filters and sorting (merge sort)
- Fingerprint or PIN lock, with balances hidden by default

## Privacy

All data stays on the phone in a local SQLite database. The release build has no internet permission.

## Limitations

Banks change their SMS wording. Messages the app cannot read are listed under "Needs review", so totals may be incomplete.

## Build

    flutter pub get
    flutter test
    flutter build apk --release

*Screenshots use sample data.*