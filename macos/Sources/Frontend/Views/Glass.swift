import AppKit
import SwiftUI
import WorklogCore

private let palette: [Color] = [0x0a84ff, 0xff9f0a, 0x30d158, 0xbf5af2, 0xff375f, 0x64d2ff].map {
    Color(red: Double($0 >> 16) / 255, green: Double($0 >> 8 & 0xff) / 255, blue: Double($0 & 0xff) / 255)
}

func projectColor(_ id: UUID, in projects: [Project]) -> Color {
    palette[(projects.firstIndex { $0.id == id } ?? 0) % palette.count]
}

let groupFill = Color(nsColor: NSColor(name: nil) { appearance in
    .white.withAlphaComponent(appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? 0.08 : 0.35)
})

let panelShape = RoundedRectangle(cornerRadius: 30, style: .continuous)

extension View {
    @ViewBuilder func panelSurface() -> some View {
        if #available(macOS 26, *) {
            background { Color.clear.glassEffect(.regular, in: panelShape) }
        } else {
            background(.ultraThinMaterial, in: panelShape)
                .overlay(panelShape.strokeBorder(.white.opacity(0.4), lineWidth: 0.5))
        }
    }

    @ViewBuilder func prominentButton() -> some View {
        if #available(macOS 26, *) {
            buttonStyle(.glassProminent).tint(.blue)
        } else {
            buttonStyle(.borderedProminent).tint(.blue)
        }
    }

    func groupBackground() -> some View {
        background(groupFill, in: .rect(cornerRadius: 16, style: .continuous))
    }

    func sectionHeader() -> some View {
        font(.callout.weight(.semibold))
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 4)
            .padding(.top, 14)
            .padding(.bottom, 6)
    }

    func emptyNote() -> some View {
        foregroundStyle(.secondary)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 26)
    }
}

struct RowGroup<Content: View>: View {
    var separatorInset: CGFloat = 12
    @ViewBuilder let content: Content

    var body: some View {
        VStack(spacing: 0) {
            Group(subviews: content) { rows in
                ForEach(rows) { row in
                    if row.id != rows.first?.id { Divider().padding(.leading, separatorInset) }
                    row
                }
            }
        }
        .groupBackground()
    }
}

struct CircleButton: View {
    let systemImage: String
    let label: String
    var on = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            let icon = Image(systemName: systemImage)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(on ? Color.white : Color.primary)
                .frame(width: 32, height: 32)
                .contentShape(.circle)
            if #available(macOS 26, *) {
                icon.glassEffect(on ? .regular.tint(.blue).interactive() : .regular.interactive(), in: .circle)
            } else {
                icon.background(on ? Color.blue : groupFill, in: .circle)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

extension Animation {
    static var glide: Animation { .spring(duration: 0.35, bounce: 0.2) }
}

struct Slide<Value: Comparable & Hashable, Content: View>: View {
    let value: Value
    let content: (Value) -> Content
    @State private var shown: Value
    @State private var forward = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(_ value: Value, @ViewBuilder content: @escaping (Value) -> Content) {
        self.value = value
        self.content = content
        _shown = State(initialValue: value)
    }

    var body: some View {
        let later = shown == value ? forward : value > shown
        ZStack(alignment: .topLeading) {
            content(shown)
                .id(shown)
                .transition(reduceMotion ? AnyTransition.opacity : .push(from: later ? .trailing : .leading))
        }
        .onChange(of: value) { _, new in
            forward = new > shown
            withAnimation(reduceMotion ? .easeInOut(duration: 0.2) : .glide) { shown = new }
        }
    }
}

struct StepButtons: View {
    let previous: String
    let next: String
    let step: (Int) -> Void

    var body: some View {
        let pair = HStack(spacing: 6) {
            CircleButton(systemImage: "chevron.left", label: previous) { step(-1) }
            CircleButton(systemImage: "chevron.right", label: next) { step(1) }
        }
        if #available(macOS 26, *) {
            GlassEffectContainer(spacing: 0) { pair }
        } else {
            pair
        }
    }
}

struct SlidingTabs<Value: Hashable>: View {
    @Binding var selection: Value
    let options: [(Value, String)]
    let label: String
    @Namespace private var segments
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 0) {
            ForEach(options, id: \.0) { tab, title in
                Button { selection = tab } label: {
                    Text(title)
                        .frame(maxWidth: .infinity, minHeight: 24)
                        .contentShape(.capsule)
                }
                .buttonStyle(.plain)
                .matchedGeometryEffect(id: tab, in: segments)
                .accessibilityAddTraits(tab == selection ? .isSelected : [])
            }
        }
        .background {
            pill
                .matchedGeometryEffect(id: selection, in: segments, isSource: false)
                .animation(reduceMotion ? nil : .glide, value: selection)
        }
        .padding(2)
        .background(groupFill, in: .capsule)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(label)
    }

    @ViewBuilder private var pill: some View {
        if #available(macOS 26, *) {
            Color.clear.glassEffect(.regular, in: .capsule)
        } else {
            Capsule().fill(.regularMaterial)
                .overlay(Capsule().strokeBorder(.white.opacity(0.4), lineWidth: 0.5))
                .shadow(color: .black.opacity(0.12), radius: 1, y: 0.5)
        }
    }
}
