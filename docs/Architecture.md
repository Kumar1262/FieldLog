# How FieldLog works

## Save path

[VisitForm](../FieldLog/VisitForm.swift) requires a nonblank shop name and an explicit outcome. [ShopPhotoPicker](../FieldLog/ShopPhotoPicker.swift) supports live capture with the system camera and selection through the Photos picker. The system camera handles preview, retakes and confirmation. Permission is requested only for live capture. Both paths scale the selected image to fit a 1200 × 1200 box and store JPEG data with the visit. Cancelling a replacement leaves the previous attachment intact. A cloud-only photo may need connectivity to download. The agent can save without it.

[VisitStore](../FieldLog/Sync.swift) inserts a [Visit](../FieldLog/Visit.swift) into SwiftData and calls `save()` before requesting any upload. Autosave is disabled. If the write fails, the context rolls back while the fields stay in the form. If the database cannot open, the app offers a retry and leaves the existing files alone. Unsaved drafts do not survive termination.

[TodayView](../FieldLog/TodayView.swift) queries the half-open local day interval, newest first. It rebuilds the interval on significant time changes and foregrounding. Sync has no date filter. A visit saved at 11:59 pm remains eligible tomorrow even though it has left the list.

## Sync lifecycle

| Visible state | Meaning | Next action |
| --- | --- | --- |
| Pending | Saved locally with no acknowledgment | Wait for a network path and an available worker |
| Syncing | The worker is sending this visit | Wait for the endpoint |
| Retry queued | Last send failed | Retry once the stored deadline has passed and a path is available |
| Synced | The endpoint accepted the payload and the acknowledgment was saved | Skip in future queries |

One main-actor worker fetches the oldest eligible visit, snapshots its values and awaits the endpoint actor. The actor writes a JSON file atomically in Application Support under `Stub/<UUID>.json`. Sending the same UUID again overwrites the same file. A crash after the write but before acknowledgment can repeat delivery. This is why the ID is assigned on the phone and retained through retries.

The worker checks for new work after every upload. A failure sets a per-visit deadline of 5, 10, 20, 40, 80, 160, then 300 seconds. A later visit can go first while another backs off. A cancellable timer wakes at the next deadline. Relaunch, reconnection, a new save and returning to the foreground also trigger checks. Only the in-flight ID and timer are transient. The stored retry state survives process death.

`NWPathMonitor` indicates that a network path exists. A real server may still be unreachable, so the send result determines success. A failed acknowledgment write rolls back the metadata and offers a retry. The app never clears pending records just because the network came back.

## Review checklist

- Try whitespace as the shop name and verify that Save stays disabled.
- On a physical iPhone, deny camera permission and check that the form and photo library stay available. Enable access in Settings, capture a shop front, retake it, then cancel a replacement and check the first photo remains.
- Attach a local photo, save offline, restart offline and compare the note and thumbnail.
- Queue two visits while offline, enable **Fail next upload**, then reconnect. The newer visit should finish while the first waits.
- Leave the list open across local midnight. The new day starts empty and the old queue continues.
- Enlarge text in Accessibility settings. Outcome buttons switch to a single column at larger sizes.

## Scope

The app is portrait-only with a light palette. There is no account, editing, history screen or retention policy. The local stub doubles storage for synced payloads and its JSON encoding adds overhead for photos. It exists to make acceptance and replay observable during development. A production service would need authentication, a retention policy, retry classification for permanent errors and a strategy for protected background uploads.
