# PCKeyboard — Xcode Setup & Testing Guide

## 1. Create the container app

1. **File → New → Project → iOS → App**
2. Settings:
   - Product Name: `PCKeyboardApp`
   - Interface: **UIKit**
   - Life Cycle: **UIKit App Delegate**
   - Language: **Swift**
3. Optionally add a single label to `ViewController.swift`:
   ```swift
   let label = UILabel()
   label.text = "Enable PCKeyboard in:\nSettings → General → Keyboard → Keyboards → Add New Keyboard"
   label.numberOfLines = 0
   label.textAlignment = .center
   // …constrain to centre of view
   ```

---

## 2. Add the keyboard extension target

1. **File → New → Target → Custom Keyboard Extension**
2. Settings:
   - Product Name: `PCKeyboard`
   - Language: **Swift**
   - Starting Point: **Custom** (not document-based)
3. Click **Finish** — choose **Don't Activate** when asked about the scheme.

---

## 3. Wire up the source files

### KeyboardViewController.swift

1. In the **PCKeyboard** group (not the app group), delete the generated
   `KeyboardViewController.swift`.
2. Drag the provided `KeyboardViewController.swift` into the **PCKeyboard** group.
   - Make sure **Target Membership** is set to **PCKeyboard only** (not the container app).

### Info.plist

Xcode auto-generates a `PCKeyboard/Info.plist`. Open it in source mode and ensure
it contains the `NSExtension` dictionary matching `PCKeyboard-Info.plist`, or
simply replace the file content entirely.

Key values to verify in Xcode's property list editor:

| Key | Value |
|-----|-------|
| `NSExtensionPrincipalClass` | `$(PRODUCT_MODULE_NAME).KeyboardViewController` |
| `NSExtensionPointIdentifier` | `com.apple.keyboard-input-mode` |
| `IsASCIICapable` | YES |
| `PrimaryLanguage` | `en-US` |
| `RequestsOpenAccess` | NO |

---

## 4. Entitlements (optional — Ctrl+V paste)

If you want `Ctrl+V` to paste from the system clipboard, you must enable full
open access:

1. Set `RequestsOpenAccess` → `YES` in Info.plist.
2. Open **Signing & Capabilities** for the **PCKeyboard** target.
3. Add capability **App Groups** and create a shared group, e.g.
   `group.com.yourname.pckeyboard`.
4. The same group must be in the **container app** entitlements so iOS
   trusts the pair.

Without open access, `UIPasteboard.general.string` returns `nil` — the
`Ctrl+V` handler degrades gracefully (inserts nothing).

---

## 5. Build & run on a physical device

> **Simulator does not support keyboard extensions.** A real device is required.

1. Select your device in the scheme picker.
2. Make sure you have a valid **Development** signing certificate / provisioning
   profile for both targets.
3. **Product → Run** (⌘R). The container app opens on the device.
4. Trust the developer certificate if prompted:
   **Settings → General → VPN & Device Management → Developer App → Trust**.

---

## 6. Enable the keyboard on device

```
Settings → General → Keyboard → Keyboards → Add New Keyboard
  → PCKeyboard
```

To allow full access (needed for Ctrl+V):
```
Settings → General → Keyboard → Keyboards → PCKeyboard → Allow Full Access → ON
```

---

## 7. Test

1. Open **Notes** (or any text field app).
2. Tap into the text area — the system keyboard appears.
3. Tap the **🌐 globe** icon to cycle to **PCKeyboard**.
4. Golden-path checks:
   - Type letters, numbers, symbols
   - Tap **⇧** once → one uppercase letter, then auto-resets
   - Double-tap **⇧** (within 0.4 s) → Caps Lock engages (blue highlight), stays until tapped again
   - Tap **Caps** → same as Caps Lock
   - Tap **Ctrl** (turns blue), then **A** → cursor jumps to start of text
   - Tap **Ctrl**, then **E** → cursor jumps to end
   - Arrow keys (←→↑↓) move the cursor
   - Scroll the function row left to reveal F7–F12

---

## Height customisation

The keyboard height is determined by Auto Layout from the stack view's content
(≈ 244 pt for 6 rows). If the system clips it, add this to `viewWillLayoutSubviews`:

```swift
override func viewWillLayoutSubviews() {
    super.viewWillLayoutSubviews()
    let h = NSLayoutConstraint(
        item: view!, attribute: .height, relatedBy: .equal,
        toItem: nil, attribute: .notAnAttribute, multiplier: 1, constant: 250
    )
    h.priority = UILayoutPriority(999)
    view.addConstraint(h)
}
```

Adjust `250` to taste; landscape is typically 200–230 pt.
