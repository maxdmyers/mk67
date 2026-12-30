import SwiftUI

struct RootView: View {
    @Bindable var model: Model
    @State private var confirmsReset = false

    var body: some View {
        VStack(spacing: 0) {
            KeyboardView(model: model)
            Toolbar(model: model, confirmsReset: $confirmsReset).padding(.top, 14)
            if confirmsReset {
                Notice(text: "Clear remapped keys and paint, and go back to plain white light?") {
                    Button("Cancel") { confirmsReset = false }
                    Button("Restore defaults") { model.restoreDefaults(); confirmsReset = false }
                }
            } else { StatusNotice(model: model) }
            Group {
                switch model.tab {
                case .effects: EffectsPanel(model: model).modifier(NeedsKeyboard(ready: model.ready))
                case .paint: PaintPanel(model: model).modifier(NeedsKeyboard(ready: model.ready))
                case .remap: RemapPanel(model: model).modifier(NeedsKeyboard(ready: model.ready))
                case .shortcuts: ShortcutsPanel(model: model)
                }
            }
            .frame(height: 334, alignment: .top)
        }
        .padding([.horizontal, .top], 16)
        .frame(width: KeyboardView.width + 32)
        .background(VisibilityReader { seen in
            model.isVisible = seen
            if seen { Task { await model.refresh() } }
        })
    }
}

private struct NeedsKeyboard: ViewModifier {
    let ready: Bool
    func body(content: Content) -> some View { content.disabled(!ready).opacity(ready ? 1 : 0.35) }
}

private struct Toolbar: View {
    @Bindable var model: Model
    @Binding var confirmsReset: Bool

    var body: some View {
        HStack(spacing: 12) {
            Tabs(selection: $model.tab)
            Toggle("Lights", isOn: Binding(get: { model.saved.isOn }, set: model.setOn))
                .toggleStyle(.switch).controlSize(.small).labelsHidden().help("Lights")
                .disabled(!model.ready)
            Menu {
                Toggle("Open at login", isOn: $model.opensAtLogin)
                Divider()
                Button("Restore defaults…") { confirmsReset = true }.disabled(!model.ready)
                Divider()
                Button("Quit MK67") { NSApp.terminate(nil) }.keyboardShortcut("q")
            } label: { Image(systemName: "ellipsis").frame(width: 20, height: 24).contentShape(Rectangle()) }
                .menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden).fixedSize()
                .accessibilityLabel("More")
        }
    }
}

private struct StatusNotice: View {
    let model: Model
    var body: some View {
        switch model.link {
        case .none: Notice(text: "Not connected. Plug in the USB cable and set the switch on the keyboard to wired.") {}
        case .dongle: Notice(text: "The dongle only carries typing. Plug in the USB cable to change settings.") {}
        case .cable where !model.hasAccess:
            Notice(text: "Turn on MK67 in Input Monitoring so it can reach the keyboard. It never reads what you type.") {
                Button("Relaunch") { model.relaunch() }
                Button("Allow access") { model.requestAccess() }.buttonStyle(.borderedProminent)
            }
        case .cable:
            if let p = model.problem { Notice(text: p) { Button("Try again") { Task { await model.refresh() } } } }
        }
    }
}

private struct Notice<Actions: View>: View {
    let text: String
    @ViewBuilder let actions: Actions
    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Text(text).fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
                actions.fixedSize()
            }
            .padding(.vertical, 12)
            Divider()
        }
    }
}

// MARK: Effects

private struct EffectsPanel: View {
    let model: Model

    var body: some View {
        let light = model.saved.light, effect = model.effect, on = model.saved.isOn
        VStack(spacing: 16) {
            LazyVGrid(columns: KeyButton.columns(4), spacing: 7) {
                ForEach(Effect.all) { e in
                    KeyButton(name: e.name, selected: on && effect?.id == e.id, glow: model.glow) { inside in
                        if inside { model.previewedEffect = e } else if model.previewedEffect?.id == e.id { model.previewedEffect = nil }
                    } action: { model.choose(e) }
                }
                KeyButton(name: "My painting", selected: on && model.saved.usesPaint, glow: model.glow) { _ in } action: {
                    if model.saved.paint.isEmpty { model.tab = .paint } else { model.showPainting() }
                }
            }
            .onDisappear { model.previewedEffect = nil }
            VStack(spacing: 4) {
                Row(label: "Color", applies: on && effect?.color == true) {
                    ColorPicker(color: light.color, rainbow: light.rainbow, extra: .rainbow) { c in
                        model.edit { if let c { $0.color = c; $0.rainbow = false } else { $0.rainbow = true } }
                    }
                }
                Row(label: "Brightness", applies: on) {
                    LevelSlider(label: "Brightness", value: light.brightness, fill: model.brightnessFill) { v in model.edit { $0.brightness = v } }
                }
                Row(label: "Speed", applies: on && effect?.speed == true) {
                    LevelSlider(label: "Speed", value: light.speed) { v in model.edit { $0.speed = v } }
                } accessory: {
                    if let axis = effect?.axis, axis != .none {
                        DirectionButton(vertical: axis == .vertical, direction: light.direction) { d in model.edit { $0.direction = d } }
                    }
                }
            }
        }
        .padding(.top, 14)
    }
}

private struct DirectionButton: View {
    let vertical: Bool
    let direction: Int
    let set: (Int) -> Void
    private static let symbols = ["arrow.right", "arrow.left", "arrow.up", "arrow.down"]
    var body: some View {
        Button { set(vertical ? (direction == 2 ? 3 : 2) : (direction == 0 ? 1 : 0)) } label: {
            Image(systemName: Self.symbols[min(3, max(0, direction))]).frame(width: 14)
        }
        .controlSize(.small)
        .help("Reverse direction")
        .accessibilityLabel("Reverse direction")
    }
}

// MARK: Paint

private struct PaintPanel: View {
    @Bindable var model: Model
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(spacing: 4) {
                Row(label: "Color") {
                    ColorPicker(color: model.brush, rainbow: false, extra: .erase) { model.brush = $0 }
                }
                Row(label: "Brightness") {
                    LevelSlider(label: "Brightness", value: model.saved.light.brightness, fill: model.brightnessFill) { v in model.edit { $0.brightness = v } }
                }
            }
            Divider()
            Text(model.brush == nil ? "Drag across the keys to erase them, or erase a group." : "Drag across the keys to color them, or color a group.")
                .foregroundStyle(.secondary)
            LazyVGrid(columns: KeyButton.columns(5), spacing: 7) {
                ForEach(Layout.groups, id: \.name) { g in
                    KeyButton(name: g.name) { inside in model.previewedGroup = inside ? g.keys : nil } action: { model.paint(g.keys) }
                }
            }
            .onDisappear { model.previewedGroup = nil }
        }
        .padding(.top, 14)
    }
}

// MARK: Remap

private struct RemapPanel: View {
    @Bindable var model: Model
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Row(label: "Applies to") {
                Picker("Applies to", selection: $model.editsFnLayer) {
                    Text("Key on its own").tag(false)
                    Text("With Fn held").tag(true)
                }
                .pickerStyle(.segmented).labelsHidden().fixedSize()
            }
            Row(label: "Mac keys") {
                HStack {
                    Text("Alt sends Option, Win sends Command")
                    Spacer()
                    Toggle("Alt sends Option, Win sends Command", isOn: Binding(get: { model.usesMacOrder }, set: model.setMacOrder))
                        .toggleStyle(.switch).controlSize(.small).labelsHidden()
                }
            }
            Divider()
            if let id = model.selectedKey, let key = Layout.byID[id] {
                KeyEditor(key: key, withFn: model.editsFnLayer, output: model.layer[key.slot]) { model.remap(id, to: $0) }
            } else {
                Text("Click a key to change what it does.").foregroundStyle(.secondary).frame(height: 44)
            }
            Divider()
            RemapList(model: model)
        }
        .padding(.top, 14)
    }
}

private struct KeyEditor: View {
    let key: Key
    let withFn: Bool
    let output: KeyOutput?
    let set: (KeyOutput?) -> Void

    var body: some View {
        let own = key.legend.isEmpty ? "SPACE" : key.legend
        HStack(spacing: 10) {
            if withFn { Keycap(legend: "FN", tone: .cool, size: 44) }
            Keycap(legend: own, tone: Finish.tone(key), size: 44)
            Image(systemName: "arrow.right").foregroundStyle(.tertiary).accessibilityLabel("sends")
            Keycap(legend: output.map(OutputGroup.legend) ?? own, size: 44)
            Text(output.map(OutputGroup.name) ?? "Unchanged").foregroundStyle(output == nil ? .secondary : .primary).padding(.leading, 4)
            Spacer(minLength: 0)
            if output != nil { Button("Reset") { set(nil) } }
            Menu("Change") {
                ForEach(OutputGroup.all) { g in
                    Menu(g.id) {
                        ForEach(g.items, id: \.output) { item in Button(item.name) { set(item.output) } }
                    }
                }
            }
            .fixedSize()
        }
        .frame(height: 44)
    }
}

/// Every changed key on this layer. Click one to edit it.
private struct RemapList: View {
    let model: Model
    var body: some View {
        let changed = Layout.keys.filter { model.layer[$0.slot] != nil }
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(changed.isEmpty ? "No changed keys. Your first change replaces any made in other apps." : "Changed keys")
                    .foregroundStyle(.secondary)
                Spacer()
                if !model.saved.base.isEmpty || !model.saved.fn.isEmpty {
                    Button("Clear all") { model.clearRemaps() }.controlSize(.small)
                }
            }
            .frame(height: 20)
            ScrollView {
                VStack(spacing: 0) {
                    ForEach(changed) { k in
                        Button { model.selectedKey = k.id } label: {
                            HStack(spacing: 0) {
                                Text(k.name).frame(width: 88 + 80, alignment: .leading)
                                Text(OutputGroup.name(model.layer[k.slot]!)).foregroundStyle(.secondary)
                                Spacer(minLength: 0)
                            }
                            .frame(height: 22).contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }
}

// MARK: Shortcuts

private struct ShortcutsPanel: View {
    @Bindable var model: Model
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                ForEach(Shortcut.all) { g in
                    VStack(alignment: .leading, spacing: 0) {
                        Text(g.id).fontWeight(.semibold).padding(.horizontal, 8).padding(.bottom, 4)
                        ForEach(g.items) { s in
                            ShortcutRow(shortcut: s, shown: model.shownShortcut?.id == s.id) { model.shownShortcut = s }
                        }
                    }
                }
            }
            .padding(.vertical, 14)
        }
        .scrollIndicators(.never)
        .padding(.horizontal, -8)
        .onAppear { if model.shownShortcut == nil { model.shownShortcut = Shortcut.all[0].items[0] } }
    }
}

private struct ShortcutRow: View {
    let shortcut: Shortcut
    let shown: Bool
    let show: () -> Void
    var body: some View {
        HStack(spacing: 3) {
            VStack(alignment: .leading, spacing: 1) {
                Text(shortcut.name)
                if let note = shortcut.note {
                    Text(note).font(.system(size: 11)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 12)
            if shortcut.hold { Text("Hold").foregroundStyle(.secondary).padding(.trailing, 4) }
            ForEach(shortcut.keys.compactMap { Layout.byID[$0] }) { Keycap(legend: $0.legend, tone: Finish.tone($0)) }
        }
        .padding(.horizontal, 8).padding(.vertical, 4)
        .background(.primary.opacity(shown ? 0.07 : 0), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
        .contentShape(Rectangle())
        .onHover { if $0 { show() } }
        .onTapGesture(perform: show)
        .accessibilityElement(children: .combine)
    }
}
