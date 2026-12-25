import AppKit
import AulaF75Core

@MainActor
final class BackupsSafetyTabView: NSView, TabRefreshable {
    private let model: AppController
    private let stack = NSStackView()

    init(model: AppController) {
        self.model = model
        super.init(frame: .zero)

        let doc = FlippedView()
        doc.translatesAutoresizingMaskIntoConstraints = false

        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 16
        stack.translatesAutoresizingMaskIntoConstraints = false
        doc.addSubview(stack)

        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: doc.topAnchor, constant: 20),
            stack.leadingAnchor.constraint(equalTo: doc.leadingAnchor, constant: 20),
            stack.trailingAnchor.constraint(equalTo: doc.trailingAnchor, constant: -20),
            stack.bottomAnchor.constraint(equalTo: doc.bottomAnchor, constant: -20),
        ])

        let scroll = makeScrollContainer(documentView: doc)
        addSubview(scroll)
        NSLayoutConstraint.activate([
            scroll.topAnchor.constraint(equalTo: topAnchor),
            scroll.bottomAnchor.constraint(equalTo: bottomAnchor),
            scroll.leadingAnchor.constraint(equalTo: leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: trailingAnchor),
        ])

        refreshFromModel()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    func refreshFromModel() {
        for v in stack.arrangedSubviews {
            stack.removeArrangedSubview(v)
            v.removeFromSuperview()
        }

        // Header
        let titleStack = NSStackView(views: [
            makeLabel("Configuration Backups", size: 13.5, weight: .semibold),
            makeLabel("Immutable factory backup on first read, plus a compact Base64 backup before every write.", size: 11.5, color: .secondaryLabelColor),
        ])
        titleStack.orientation = .vertical
        titleStack.alignment = .leading
        titleStack.spacing = 2
        let importBtn = NSButton(title: "Import JSON…", target: self, action: #selector(importClicked))
        let saveBtn = NSButton(title: "Save Manual Backup", target: self, action: #selector(manualBackupClicked))
        saveBtn.isEnabled = model.liveSnapshot != nil
        let headerRow = NSStackView(views: [titleStack, NSView(), importBtn, saveBtn])
        headerRow.orientation = .horizontal
        headerRow.alignment = .centerY
        headerRow.spacing = 8
        stack.addArrangedSubview(headerRow)
        headerRow.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true

        // Backup rows (lightweight metadata only; full snapshot loaded lazily on export/restore)
        if model.backupItems.isEmpty {
            let emptyCard = CardView(cornerRadius: 12)
            let lbl = makeLabel("No backups yet. Backups appear automatically the first time you read from your AULA F75.", size: 12.5, color: .secondaryLabelColor)
            emptyCard.addSubview(lbl)
            NSLayoutConstraint.activate([
                emptyCard.heightAnchor.constraint(equalToConstant: 80),
                lbl.centerXAnchor.constraint(equalTo: emptyCard.centerXAnchor),
                lbl.centerYAnchor.constraint(equalTo: emptyCard.centerYAnchor),
            ])
            stack.addArrangedSubview(emptyCard)
            emptyCard.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true
        } else {
            let card = CardView(cornerRadius: 12)
            let rows = NSStackView()
            rows.orientation = .vertical
            rows.alignment = .leading
            rows.spacing = 0
            rows.translatesAutoresizingMaskIntoConstraints = false

            for (i, item) in model.backupItems.enumerated() {
                let row = buildBackupRow(item)
                rows.addArrangedSubview(row)
                row.widthAnchor.constraint(equalTo: rows.widthAnchor).isActive = true
                if i + 1 < model.backupItems.count {
                    let sep = HairlineView(.horizontal)
                    rows.addArrangedSubview(sep)
                    sep.widthAnchor.constraint(equalTo: rows.widthAnchor).isActive = true
                }
            }
            card.addSubview(rows)
            NSLayoutConstraint.activate([
                rows.topAnchor.constraint(equalTo: card.topAnchor),
                rows.bottomAnchor.constraint(equalTo: card.bottomAnchor),
                rows.leadingAnchor.constraint(equalTo: card.leadingAnchor),
                rows.trailingAnchor.constraint(equalTo: card.trailingAnchor),
            ])
            stack.addArrangedSubview(card)
            card.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true
        }

        // Hardware recovery
        stack.addArrangedSubview(makeLabel("Hardware Recovery Shortcut", size: 13.5, weight: .semibold))
        let recoveryCard = CardView(
            fillColor: NSColor.systemOrange.withAlphaComponent(0.09),
            borderColor: NSColor.systemOrange.withAlphaComponent(0.25),
            cornerRadius: 12
        )
        let rIcon = NSImageView(image: makeSymbolImage("arrow.counterclockwise.circle.fill", size: 22, color: .systemOrange) ?? NSImage())
        let rText = NSStackView(views: [
            makeLabel("If your keyboard ever feels stuck, hold Fn + Esc for 3–5 seconds.", size: 12.5, weight: .semibold),
            makeWrappingLabel("This triggers the keyboard's built-in factory reset without software. This app locks Fn, Esc, and Fn+Esc so that recovery path stays intact.", size: 11.5),
        ])
        rText.orientation = .vertical
        rText.alignment = .leading
        rText.spacing = 2
        let rRow = NSStackView(views: [rIcon, rText])
        rRow.orientation = .horizontal
        rRow.alignment = .centerY
        rRow.spacing = 12
        rRow.translatesAutoresizingMaskIntoConstraints = false
        recoveryCard.addSubview(rRow)
        NSLayoutConstraint.activate([
            rRow.topAnchor.constraint(equalTo: recoveryCard.topAnchor, constant: 14),
            rRow.bottomAnchor.constraint(equalTo: recoveryCard.bottomAnchor, constant: -14),
            rRow.leadingAnchor.constraint(equalTo: recoveryCard.leadingAnchor, constant: 14),
            rRow.trailingAnchor.constraint(equalTo: recoveryCard.trailingAnchor, constant: -14),
        ])
        stack.addArrangedSubview(recoveryCard)
        recoveryCard.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true

        // Audit log
        stack.addArrangedSubview(makeLabel("Safety Audit Log", size: 13.5, weight: .semibold))
        let logCard = CardView(cornerRadius: 12)
        let logStack = NSStackView()
        logStack.orientation = .vertical
        logStack.alignment = .leading
        logStack.spacing = 6
        logStack.translatesAutoresizingMaskIntoConstraints = false
        if model.auditLog.isEmpty {
            logStack.addArrangedSubview(makeLabel("No events recorded yet.", size: 12, color: .secondaryLabelColor))
        } else {
            let df = DateFormatter()
            df.timeStyle = .medium
            df.dateStyle = .none
            for entry in model.auditLog.prefix(40) {
                let timeLbl = makeLabel(df.string(from: entry.timestamp), size: 11, color: .secondaryLabelColor, monospaced: true)
                timeLbl.widthAnchor.constraint(equalToConstant: 82).isActive = true
                let lvlColor: NSColor = switch entry.level {
                case .info: .secondaryLabelColor
                case .safety: .systemGreen
                case .warning: .systemOrange
                case .error: .systemRed
                }
                let lvlLbl = makeLabel(entry.level.rawValue.uppercased(), size: 10.5, weight: .bold, color: lvlColor)
                lvlLbl.widthAnchor.constraint(equalToConstant: 52).isActive = true
                let msgLbl = makeWrappingLabel(entry.message, size: 11.5, color: .labelColor)
                let line = NSStackView(views: [timeLbl, lvlLbl, msgLbl])
                line.orientation = .horizontal
                line.alignment = .firstBaseline
                line.spacing = 8
                logStack.addArrangedSubview(line)
                line.widthAnchor.constraint(equalTo: logStack.widthAnchor).isActive = true
            }
        }
        logCard.addSubview(logStack)
        NSLayoutConstraint.activate([
            logStack.topAnchor.constraint(equalTo: logCard.topAnchor, constant: 12),
            logStack.bottomAnchor.constraint(equalTo: logCard.bottomAnchor, constant: -12),
            logStack.leadingAnchor.constraint(equalTo: logCard.leadingAnchor, constant: 14),
            logStack.trailingAnchor.constraint(equalTo: logCard.trailingAnchor, constant: -14),
        ])
        stack.addArrangedSubview(logCard)
        logCard.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true
    }

    private func buildBackupRow(_ item: BackupMetadata) -> NSView {
        let row = NSView()
        row.translatesAutoresizingMaskIntoConstraints = false
        let icon = NSImageView(image: makeSymbolImage(item.isFactoryFirstRead ? "lock.doc.fill" : "doc.text.fill", size: 16, color: item.isFactoryFirstRead ? .systemGreen : .secondaryLabelColor) ?? NSImage())
        let titleRow = NSStackView(views: [makeLabel(item.label, size: 12.5, weight: .medium)])
        titleRow.spacing = 6
        if item.isFactoryFirstRead {
            titleRow.addArrangedSubview(PillView(text: "IMMUTABLE", tint: .systemGreen, fontSize: 9.5, bold: true))
        }
        let sub = makeLabel("\(item.sourceTransport.rawValue) · \(item.createdAt.formatted(date: .abbreviated, time: .shortened))", size: 11, color: .secondaryLabelColor)
        let textCol = NSStackView(views: [titleRow, sub])
        textCol.orientation = .vertical
        textCol.alignment = .leading
        textCol.spacing = 2

        let exportBtn = BackupActionButton(title: "Export…", item: item) { [weak self] meta in
            self?.model.exportBackup(meta)
        }
        let restoreBtn = BackupActionButton(title: "Stage Restore", item: item) { [weak self] meta in
            self?.model.stageRestore(from: meta)
        }
        restoreBtn.isEnabled = model.liveSnapshot != nil

        let btnRow = NSStackView(views: [exportBtn, restoreBtn])
        btnRow.spacing = 8

        let outer = NSStackView(views: [icon, textCol, NSView(), btnRow])
        outer.orientation = .horizontal
        outer.alignment = .centerY
        outer.spacing = 10
        outer.translatesAutoresizingMaskIntoConstraints = false
        row.addSubview(outer)
        NSLayoutConstraint.activate([
            outer.topAnchor.constraint(equalTo: row.topAnchor, constant: 10),
            outer.bottomAnchor.constraint(equalTo: row.bottomAnchor, constant: -10),
            outer.leadingAnchor.constraint(equalTo: row.leadingAnchor, constant: 14),
            outer.trailingAnchor.constraint(equalTo: row.trailingAnchor, constant: -14),
        ])
        return row
    }

    @objc private func importClicked() { model.importBackup() }
    @objc private func manualBackupClicked() { model.createManualBackup() }
}

@MainActor
private final class BackupActionButton: NSButton {
    private let item: BackupMetadata
    private let handler: (BackupMetadata) -> Void

    init(title: String, item: BackupMetadata, handler: @escaping (BackupMetadata) -> Void) {
        self.item = item
        self.handler = handler
        super.init(frame: .zero)
        self.title = title
        self.bezelStyle = .rounded
        self.target = self
        self.action = #selector(clicked)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    @objc private func clicked() { handler(item) }
}
