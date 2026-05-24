import UIKit

// Provides proportional intrinsic width so UIStackView.fillProportionally
// can scale all keys together rather than treating them as equal-width.
private final class PCKeyButton: UIButton {
    private let unit: Double
    init(widthUnit: Double) { self.unit = widthUnit; super.init(frame: .zero) }
    required init?(coder: NSCoder) { fatalError("use init(widthUnit:)") }
    override var intrinsicContentSize: CGSize { CGSize(width: 28 * unit, height: 36) }
}

// MARK: - KeyboardViewController

final class KeyboardViewController: UIInputViewController {

    // MARK: Modifier state — each didSet calls refreshModifiers()
    private var isShiftActive = false { didSet { refreshModifiers() } }
    private var isCapsActive  = false { didSet { refreshModifiers() } }
    private var isCtrlActive  = false { didSet { refreshModifiers() } }
    private var isAltActive   = false { didSet { refreshModifiers() } }
    private var lastShiftDate: Date?

    private let haptic  = UIImpactFeedbackGenerator(style: .light)
    // Tracks all buttons that need colour updates when modifiers toggle
    private var modRefs: [String: [UIButton]] = [:]

    // MARK: Theme
    private let cBG  = UIColor(red: 30/255,  green: 30/255,  blue: 30/255,  alpha: 1)
    private let cKey = UIColor(red: 58/255,  green: 58/255,  blue: 58/255,  alpha: 1)
    private let cOn  = UIColor.systemBlue
    private let cTxt = UIColor.white

    // MARK: - Lifecycle

    override func viewDidLoad() {
        super.viewDidLoad()
        haptic.prepare()
        view.backgroundColor = cBG
        buildKeyboard()
    }

    // MARK: - Layout

    private func buildKeyboard() {
        let root = UIStackView()
        root.axis    = .vertical
        root.spacing = 4
        root.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(root)
        NSLayoutConstraint.activate([
            root.topAnchor.constraint(equalTo: view.topAnchor, constant: 6),
            root.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 3),
            root.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -3),
            root.bottomAnchor.constraint(lessThanOrEqualTo: view.bottomAnchor, constant: -4)
        ])

        root.addArrangedSubview(makeFuncRow())

        // (title, width-multiplier) — base unit is 28 pt inside PCKeyButton
        let rows: [[(String, Double)]] = [
            [("~`",1),("1",1),("2",1),("3",1),("4",1),("5",1),("6",1),
             ("7",1),("8",1),("9",1),("0",1),("-",1),("=",1),("⌫",1.5)],

            [("Tab",1.5),("Q",1),("W",1),("E",1),("R",1),("T",1),("Y",1),
             ("U",1),("I",1),("O",1),("P",1),("[",1),("]",1),("\\",1)],

            [("Caps",1.75),("A",1),("S",1),("D",1),("F",1),("G",1),("H",1),
             ("J",1),("K",1),("L",1),(";",1),("'",1),("↵",1.75)],

            [("⇧",2),("Z",1),("X",1),("C",1),("V",1),("B",1),("N",1),
             ("M",1),(",",1),(".",1),("/",1),("⇧",2)],

            [("Ctrl",1),("Alt",1),("Cmd",1),("🌐",1),("Space",5),
             ("←",1),("↑",1),("↓",1),("→",1)]
        ]
        for row in rows { root.addArrangedSubview(makeRow(row)) }
    }

    /// Esc + F1–F12 + Del in a horizontally-scrollable strip.
    private func makeFuncRow() -> UIScrollView {
        let scroll = UIScrollView()
        scroll.showsHorizontalScrollIndicator  = false
        scroll.translatesAutoresizingMaskIntoConstraints = false
        scroll.heightAnchor.constraint(equalToConstant: 30).isActive = true

        let hStack = UIStackView()
        hStack.axis    = .horizontal
        hStack.spacing = 4
        hStack.translatesAutoresizingMaskIntoConstraints = false
        scroll.addSubview(hStack)
        NSLayoutConstraint.activate([
            hStack.topAnchor.constraint(equalTo: scroll.topAnchor),
            hStack.leadingAnchor.constraint(equalTo: scroll.leadingAnchor),
            hStack.trailingAnchor.constraint(equalTo: scroll.trailingAnchor),
            hStack.bottomAnchor.constraint(equalTo: scroll.bottomAnchor),
            hStack.heightAnchor.constraint(equalTo: scroll.heightAnchor)
        ])
        ["Esc","F1","F2","F3","F4","F5","F6","F7","F8","F9","F10","F11","F12","Del"]
            .forEach { hStack.addArrangedSubview(makeKey(title: $0, width: 1)) }
        return scroll
    }

    /// Horizontal row of keys. fillProportionally lets each key claim its proportional share.
    func makeRow(_ keys: [(String, Double)]) -> UIStackView {
        let s = UIStackView()
        s.axis         = .horizontal
        s.spacing      = 4
        s.distribution = .fillProportionally
        keys.forEach { s.addArrangedSubview(makeKey(title: $0.0, width: $0.1)) }
        return s
    }

    /// Single styled key button. `width` is a multiplier; 1 = 28 pt base unit.
    func makeKey(title: String, width: Double) -> UIButton {
        let btn = PCKeyButton(widthUnit: width)
        btn.setTitle(title, for: .normal)
        btn.setTitleColor(cTxt, for: .normal)
        btn.titleLabel?.font = .systemFont(ofSize: 12, weight: .medium)
        btn.titleLabel?.adjustsFontSizeToFitWidth = true
        btn.titleLabel?.minimumScaleFactor = 0.5
        btn.backgroundColor     = cKey
        btn.layer.cornerRadius  = 5
        btn.layer.shadowColor   = UIColor.black.cgColor
        btn.layer.shadowOffset  = CGSize(width: 0, height: 1)
        btn.layer.shadowOpacity = 0.5
        btn.layer.shadowRadius  = 1
        btn.clipsToBounds = false   // required for shadow to render
        btn.addTarget(self, action: #selector(keyDown(_:)), for: .touchDown)
        btn.addTarget(self, action: #selector(keyUp(_:)),
                      for: [.touchUpInside, .touchUpOutside, .touchCancel])
        // Register modifier buttons for tint refresh
        if ["⇧", "Caps", "Ctrl", "Alt"].contains(title) {
            modRefs[title, default: []].append(btn)
        }
        return btn
    }

    // MARK: - Touch / animation

    @objc private func keyDown(_ sender: UIButton) {
        haptic.impactOccurred()
        UIView.animate(withDuration: 0.05) {
            sender.transform = CGAffineTransform(scaleX: 0.85, y: 0.85)
        }
    }

    @objc private func keyUp(_ sender: UIButton) {
        UIView.animate(withDuration: 0.1) { sender.transform = .identity }
        guard let title = sender.currentTitle else { return }
        handleKey(title)
    }

    // MARK: - Key dispatch

    private func handleKey(_ title: String) {
        let proxy = textDocumentProxy
        switch title {
        case "⌫":
            proxy.deleteBackward()
        case "Tab":
            proxy.insertText("\t")
        case "↵":
            proxy.insertText("\n")
        case "Space":
            proxy.insertText(" ")
        case "←":
            proxy.adjustTextPosition(byCharacterOffset: -1)
        case "→":
            proxy.adjustTextPosition(byCharacterOffset: 1)
        case "↑":
            // No line-level API; approximate by jumping back ~40 chars
            proxy.adjustTextPosition(byCharacterOffset: -40)
        case "↓":
            proxy.adjustTextPosition(byCharacterOffset: 40)
        case "🌐":
            advanceToNextInputMode()
        case "⇧":
            handleShift(); return
        case "Caps":
            isCapsActive.toggle(); isShiftActive = false; return
        case "Ctrl":
            isCtrlActive.toggle(); return
        case "Alt":
            isAltActive.toggle(); return
        case "Cmd", "Esc", "Del",
             "F1","F2","F3","F4","F5","F6","F7","F8","F9","F10","F11","F12":
            return  // no-op
        default:
            insertChar(title)
        }
        // One-shot: reset toggle-modifiers after any productive keystroke
        if isCtrlActive { isCtrlActive = false }
        if isAltActive  { isAltActive  = false }
    }

    private func insertChar(_ raw: String) {
        let proxy = textDocumentProxy

        if isCtrlActive {
            // Standard Unix / Mac control sequences
            switch raw.uppercased() {
            case "C": proxy.insertText("\u{0003}")                          // ETX
            case "V": proxy.insertText(UIPasteboard.general.string ?? "")  // needs open access
            case "Z": proxy.insertText("\u{001A}")                          // SUB
            case "A": proxy.adjustTextPosition(byCharacterOffset: -100_000) // BOL
            case "E": proxy.adjustTextPosition(byCharacterOffset:  100_000) // EOL
            default:  break
            }
            return
        }

        let active = isShiftActive || isCapsActive
        let char: String
        if raw.count > 1 {
            // Keys like "~`": first char is shifted symbol, second is unshifted
            char = active ? String(raw.prefix(1)) : String(raw.suffix(1))
        } else {
            char = active ? shifted(raw) : raw.lowercased()
        }
        proxy.insertText(char)

        // One-shot shift: auto-disables after a single character (caps lock stays)
        if isShiftActive { isShiftActive = false }
    }

    private func shifted(_ key: String) -> String {
        let map: [String: String] = [
            "1":"!", "2":"@", "3":"#", "4":"$",  "5":"%",
            "6":"^", "7":"&", "8":"*", "9":"(",  "0":")",
            "-":"_", "=":"+", "[":"{", "]":"}",  "\\":"|",
            ";":":", "'":"\"",",":"<", ".":">",  "/":"?"
        ]
        return map[key] ?? key.uppercased()
    }

    // MARK: - Modifier logic

    private func handleShift() {
        let now = Date()
        if let last = lastShiftDate, now.timeIntervalSince(last) < 0.4 {
            // Double-tap engages Caps Lock
            isCapsActive  = true
            isShiftActive = false
        } else {
            isShiftActive.toggle()
            if isShiftActive { isCapsActive = false }
        }
        lastShiftDate = now
    }

    private func refreshModifiers() {
        modRefs["⇧"]?.forEach   { $0.backgroundColor = (isShiftActive || isCapsActive) ? cOn : cKey }
        modRefs["Caps"]?.forEach { $0.backgroundColor =  isCapsActive  ? cOn : cKey }
        modRefs["Ctrl"]?.forEach { $0.backgroundColor =  isCtrlActive  ? cOn : cKey }
        modRefs["Alt"]?.forEach  { $0.backgroundColor =  isAltActive   ? cOn : cKey }
    }
}
