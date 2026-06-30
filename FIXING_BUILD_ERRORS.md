# Fixing the two build errors

You hit two errors. Both are about signing, and this version of the project fixes
the hard part for you. Follow the steps for your situation.

---

## What the errors meant

**Error 1 — "Personal development teams do not support iCloud and Push Notifications."**
Free Apple accounts (your "yousef jadoa" personal team) are not allowed to use
iCloud sync or Push Notifications. The project originally requested both.

**Error 2 — "No Mac App Development provisioning profiles were found."**
Notice it says **Mac**. Xcode was trying to build for "My Mac," not your iPhone/iPad.

**"No such module 'UIKit'" / "Unable to resolve module 'MessageUI'."**
Same root cause as Error 2. UIKit, MessageUI, PencilKit and PDFKit are **iOS-only**
frameworks — they do not exist on macOS. When the destination is "My Mac," the
compiler can't find them. Switch the destination to an iPhone, iPad, or iOS
Simulator and these errors disappear. The project is now pinned to iOS only, so
"My Mac" should no longer even appear as an option.

### IMPORTANT if you are on a cloud Mac (e.g. Rentamac, MacinCloud)

A cloud Mac cannot see a phone plugged into YOUR computer — its USB ports are in a
data center. So you have two ways to proceed:

- **Run in the iOS Simulator** (fastest way to see it working): destination dropdown →
  under "iOS Simulators" pick e.g. **iPhone 15** → Run. Note: the Simulator has no real
  camera, and it does not install on your physical phone.
- **Build an .ipa and sideload from your PC** (how you get it onto your real devices):
  destination → **Any iOS Device (arm64)** → **Product → Archive** →
  **Distribute App → Custom → Export** to get a `.ipa`. Download it to your PC, then
  install with **AltStore** or **Sideloadly** (both run on Windows and push to a
  plugged-in iPhone over your own USB). AltStore can auto-refresh the app so the free
  7-day expiry stops mattering.

---

## This project is now set to the FREE path

I removed iCloud and Push from the project so it builds on a free account:

- **No iCloud capability** → no signing error.
- **Local notifications still work** (appointment reminders) — these don't need the
  paid push entitlement.
- **Trade-off:** data is stored **locally on each device**. Your iPhone and iPad will
  each have their own separate data — they will NOT auto-sync. (See "Upgrade to sync"
  below to turn syncing on later.)

### Steps to build now (free)

1. Open the project in Xcode.
2. Select the **AutoDetailManager** target → **Signing & Capabilities** tab.
3. **Team:** select your personal team ("yousef jadoa").
4. **Bundle Identifier:** change `com.yourcompany.AutoDetailManager` to something
   unique and lowercase, e.g. `com.yousef.freshride`. (Apple rejects "yourcompany"
   and needs it globally unique.)
5. If you still see **iCloud** or **Push Notifications** rows under Capabilities,
   click the small **×** on each to remove them. (They should already be gone.)
6. **Fix Error 2 — pick the right destination:** at the top of the Xcode window,
   next to the app name, click the destination dropdown and choose your **iPhone**
   (plugged in via cable, unlocked, "Trust This Computer" tapped) — NOT "My Mac"
   and NOT "Any iOS Device."
7. Press **▶ Run**.
8. On the iPhone, the first launch is blocked by Apple. Go to
   **Settings → General → VPN & Device Management → [your Apple ID] → Trust**.
   Then tap the app again.
9. Repeat steps 6–8 with the **iPad** as the destination.

> Free-account reminder: apps signed with a free account **stop working after 7 days**
> and must be re-run from Xcode to refresh. For a daily business tool this gets
> annoying — the paid path below removes that limit and adds sync.

---

## Upgrade to sync (paid — $99/year, recommended for two devices)

When you're ready for real iPhone↔iPad sync and no 7-day expiry:

1. Enroll at **developer.apple.com/programs** ($99/year).
2. In Xcode, target → **Signing & Capabilities** → **+ Capability** → add **iCloud**,
   then tick **CloudKit**. Let Xcode create the container
   (`iCloud.com.yousef.freshride` or similar).
3. Add **+ Capability → Background Modes** and tick **Remote notifications**
   (optional; only needed if you later add server push — local reminders work without it).
4. Open `AutoDetailManagerApp.swift` and change this one line:
   ```swift
   let config = ModelConfiguration(schema: schema, cloudKitDatabase: .none)
   ```
   to:
   ```swift
   let config = ModelConfiguration(schema: schema, cloudKitDatabase: .automatic)
   ```
5. Make sure both devices are signed into the **same iCloud account**, rebuild to each,
   and data will sync automatically.

---

## Quick checklist if a build still fails

- Destination is your **iPhone/iPad**, not "My Mac" → fixes the "Mac profile" error.
- **Bundle ID** is unique and lowercase, no "yourcompany".
- **Team** is selected (not "None").
- On free account: **no iCloud / Push** rows under Capabilities.
- Device is **unlocked** and **trusted** during the build.
