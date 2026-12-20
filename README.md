# FieldLog

An iPhone app for logging shop visits between stops, even without a signal. Save a visit, put the phone away, and check its sync status when you come back.

[Watch the offline save and relaunch demo](docs/FieldLog.mp4)

<p>
  <img src="docs/today.png" width="30%" alt="Today’s visits before the first stop">
  <img src="docs/form.png" width="30%" alt="Logging an order at Willow Bakery">
  <img src="docs/pending.png" width="30%" alt="Willow Bakery still pending after an offline restart">
</p>

## Run

From the cloned repository on a Mac with Xcode selected and an iOS 17 or newer iPhone simulator installed, run

```sh
bash run.sh
```

The script prefers a booted iPhone, builds the shared FieldLog scheme, installs the app and opens Simulator. To choose a particular simulator, set `DEVICE_ID` to its UDID from `xcrun simctl list devices available`. The first boot may take longer while Xcode prepares the runtime. The script uses the Python 3 supplied with Xcode.

Alternatively, open **FieldLog.xcodeproj**, select **FieldLog** and an iPhone simulator, then press **⌘R**. No packages, server, signing team or API keys are needed for Simulator.

The project uses Swift 6 language mode, SwiftUI and SwiftData. It targets iPhone on iOS 17.0 and later. Development toolchain was Xcode 26.4.1 with Swift 6.3.1 and the iOS 26.4 SDK.

## Try a visit offline

1. Tap the **Online** badge and enable **Simulate offline**. You can also start in this mode with `bash run.sh offline`.
2. Tap **Log visit**, enter a shop name and choose an outcome. Optionally add a note and a shop photo. Tap **Save visit**.
3. Look for **Pending**. Stop and relaunch with `bash run.sh offline` to check that the record is still there. The simulation switches reset at launch, so include the flag to stay offline.
4. On a connected simulator, tap **Offline demo** and turn off **Simulate offline**. Watch the visit change to **Syncing** and then **Synced**.
5. Turn on **Fail next upload** and save another visit. It shows **Retry queued** before automatically trying again after five seconds.

**Synced** means the local stub accepted a copy in the app container. No data leaves the phone. Deleting the app deletes both copies.

## Add a shop photo

On an iPhone, tap **Take photo** and grant camera access when prompted. Use the live preview, then choose **Retake** or **Use Photo**. You can remove or replace the attachment before saving. Camera capture works offline and the app keeps the image with the visit without writing another copy to your Photos library.

On Simulator, use **Choose photo** to pick an existing picture. If camera access is denied on a phone, the alert offers a shortcut to Settings. Photos are optional, so you can always finish logging a visit.

For a physical iPhone build, select your development team under **Signing & Capabilities** in Xcode and use a unique bundle identifier if prompted.

## Tests

```sh
bash run.sh test
```

Or press **⌘U** in Xcode. The [Swift Testing suite](FieldLogTests/SyncTests.swift) exercises persistence across reopening, failed uploads, retry deadlines, queue ordering and duplicate delivery. The [UI test](FieldLogUITests/VisitFlowTests.swift) saves a visit offline and verifies it after terminating and relaunching the app. It uses a separate store for each run.

### Verification

On an iPhone 17 simulator running iOS 26.4.1, all seven tests passed. Four cover sync and persistence, one checks JPEG resizing, and two cover the UI. The offline UI test opened the app in offline mode, saved an order at Willow Bakery, terminated the process, then checked the shop name, outcome and pending status on relaunch. The recording above comes from this test, with the launch wait shortened. The second UI test simulates a missing camera and verifies that the form and Photos picker remain usable. The unsigned iPhone Release build compiled successfully. Live camera capture still needs a physical-device check.

## Design choices

- The form closes only after a successful local save. A failed save leaves the form open for another attempt.
- Today uses the phone’s local calendar. Older visits stay on disk and can still sync after midnight.
- A visit doubles as its queue entry. There is no second queue to rebuild after a crash.
- The connection badge includes demo controls because a simulator can have network access even when a tester wants to exercise failure cases.

Read [How FieldLog works](docs/Architecture.md) for the data flow, trade-offs and verification checklist. Built with assistance from OpenAI Codex.

## What I’d change next

I’d replace the local stub with an authenticated upload API that deduplicates by visit ID. I’d test the case where the server saves a visit but the phone loses the response. The current stub lets me check that replay behavior locally. Sync currently runs while the app is active and resumes when it reopens. For long days with the phone locked, I’d add background transfers.
