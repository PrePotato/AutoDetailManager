# Auto Detailing Manager — iOS App

A private iOS app to organize a car detailing business. Runs on **iPhone and iPad**,
syncs via **iCloud**, defaults to **German** (English included). Built with SwiftUI + SwiftData.

## What it does

- **Calendar** — day/month view, create/edit/delete appointments, status tracking.
- **Customers & vehicles** — store contacts and their cars.
- **Detailing plans** — editable list of main plans + add-ons with prices (pre-seeded in German).
- **Before/after photos** — capture per car zone; a checklist shows **which zones still need a before or after shot**, with a completion percentage.
- **Handover forms** — two FreshRide forms per appointment: **Fahrzeugannahme** (check-in, with before/after photo-consent choice) and **Fahrzeugübergabe** (check-out, with optional remarks). Each is signed on-screen and exports as a branded PDF.
- **Reminders** — per-appointment notification (none / at time / 15 min / 30 min / 1 h / 2 h / 1 day before).
- **Invoice** — generated from the selected plans, viewable as PDF and **emailable to the customer** (no payment processing).
- **iCloud sync** — all data syncs automatically between your iPhone and iPad on the same Apple ID.

## Requirements

- A **Mac with Xcode 15.4+**.
- An **Apple Developer account** (free works for installing on your own devices; iCloud sync requires the iCloud capability, which a paid account makes smoother).
- iOS 17+ on both devices.

## Setup (one-time, ~10 minutes)

1. Open `AutoDetailManager.xcodeproj` in Xcode.
2. Select the **AutoDetailManager** target → **Signing & Capabilities**.
   - Set **Team** to your Apple ID/developer team.
   - Change the **Bundle Identifier** from `com.yourcompany.AutoDetailManager` to something unique to you, e.g. `com.deinname.autodetailing`.
3. Under **Signing & Capabilities**, confirm **iCloud** is enabled with **CloudKit** checked, and the container is `iCloud.<your bundle id>`. If Xcode shows an error, click the **+ Capability** button, add **iCloud**, tick **CloudKit**, and let Xcode create the container.
   - Update the container name in `AutoDetailManager.entitlements` to match if needed.
4. Plug in your **iPhone**, select it as the run destination, press **▶ Run**. Trust the developer profile on the device if prompted (Settings → General → VPN & Device Management).
5. Repeat step 4 with your **iPad**, signed into the **same iCloud account**. Data will sync automatically.

## Notes

- **Language**: the app follows the device language. Set your devices to German for German, or English for English. Default development region is German.
- **Plans**: edit or add plans/prices anytime in the **Pakete** (Plans) tab. Your business name, address, waiver template, and an optional invoice footer (e.g. a Kleinunternehmer note) live in **Einstellungen** (Settings).
- **Photos** are stored in the database and sync via iCloud; they're compressed on capture to keep sync fast.
- **Emailing invoices** uses the device Mail app. If Mail isn't set up, a share sheet appears so you can send via any app.
- This app is **internal/private** — it is not designed for the App Store or public customers, though you can still distribute it to your own devices.

## Project structure

```
AutoDetailManager/
├── AutoDetailManagerApp.swift     App entry, CloudKit container, seed data
├── Models/Models.swift            SwiftData models
├── Helpers/                       Photo coverage, PDF builder, UIKit bridges
├── Views/                         Calendar, customers, plans, photos, waiver, settings
├── Resources/de.lproj/            German strings
├── Resources/en.lproj/            English strings
├── Info.plist
└── AutoDetailManager.entitlements iCloud/CloudKit
```

## Things you may want to customize later

- Invoice numbering, logo, and VAT lines (currently a clean line-item PDF with totals).
- Apple Pencil pressure for signatures.
- Push notification reminders before appointments (the background mode is already enabled).
