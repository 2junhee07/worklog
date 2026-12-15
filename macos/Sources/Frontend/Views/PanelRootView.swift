import SwiftUI
import WorklogCore

struct PanelRootView: View {
    let store: WorklogStore
    @Bindable var state: PanelState
    let hide: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let memoOpen = state.memo != nil
        let shift = memoOpen && !reduceMotion
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                CircleButton(systemImage: state.isPinned ? "pin.fill" : "pin", label: "패널 고정",
                             on: state.isPinned) { state.isPinned.toggle() }
                    .help("고정")
                    .accessibilityAddTraits(state.isPinned ? .isSelected : [])
                Text("업무관리").font(.system(size: 20, weight: .bold))
            }
            .padding(.horizontal, 16)
            .padding(.top, 16)
            .padding(.bottom, 10)
            ZStack(alignment: .topLeading) {
                VStack(alignment: .leading, spacing: 0) {
                    EntryFormView(store: store, state: state)
                    SlidingTabs(selection: $state.tab, options: PanelState.Tab.allCases.map { ($0, $0.rawValue) },
                                label: "보기")
                        .padding(.horizontal, 14)
                        .padding(.bottom, 10)
                    ScrollView {
                        Slide(state.tab) { tab in
                            switch tab {
                            case .list: FolderListView(store: store, state: state)
                            case .calendar: CalendarView(store: store, state: state).id(state.revealCount)
                            case .week: WeekView(store: store, state: state).id(state.revealCount)
                            }
                        }
                        .padding(.horizontal, 14)
                        .padding(.bottom, 16)
                    }
                }
                .visualEffect { content, proxy in content.offset(x: shift ? -proxy.size.width : 0) }
                .opacity(memoOpen ? 0 : 1)
                .disabled(memoOpen)
                .accessibilityHidden(memoOpen)
                if let entry = state.memo {
                    MemoPage(store: store, state: state, entry: entry)
                        .id(entry.id)
                        .transition(reduceMotion ? .opacity
                                    : .asymmetric(insertion: .push(from: .trailing), removal: .push(from: .leading)))
                }
            }
            .animation(reduceMotion ? .easeInOut(duration: 0.2) : .glide, value: state.memo?.id)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .clipShape(panelShape)
        .panelSurface()
        .overlay { if state.isPinned { panelShape.strokeBorder(.blue, lineWidth: 2) } }
        .padding(8)
        .ignoresSafeArea()
        .onExitCommand(perform: hide)
    }
}

extension PanelState.Tab: Comparable {
    static func < (a: Self, b: Self) -> Bool { allCases.firstIndex(of: a)! < allCases.firstIndex(of: b)! }
}
