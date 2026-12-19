import SwiftUI

@main struct YorungeApp: App {
  @StateObject private var book = BookModel()
  var body: some Scene {
    WindowGroup("Yörünge", id: "main") { Root().environmentObject(book) }
      #if os(macOS)
        .defaultSize(width: 1210, height: 845)
        .commands {
          CommandGroup(replacing: .newItem) {
            Button("Yeni görev") { book.new(.task) }.keyboardShortcut("n")
            Button("Yeni etkinlik") { book.new(.event, Date()) }.keyboardShortcut("e")
            Button("Bugün") {
              book.date = Date()
              book.page = .home
            }.keyboardShortcut("t")
            Button("Takvim") { book.page = .calendar }.keyboardShortcut("2")
            Button("Odak") { book.page = .focus }.keyboardShortcut(
              "f", modifiers: [.command, .shift])
          }
        }
      #endif
  }
}
struct Root: View {
  @EnvironmentObject var book: BookModel
  @Environment(\.scenePhase) var phase
  @AppStorage("appearance") var appearance = "Koyu"
  @AppStorage("autoLock") var autoLock = 0
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @AppStorage("openingEnabled") private var openingEnabled = true
  @State private var launching = !ProcessInfo.processInfo.arguments.contains("-UITest")
  @State var left: Date?
  private var showingOpening: Bool { launching && openingEnabled && !reduceMotion }
  var body: some View {
    Group {
      if book.loading {
        ProgressView("Yörünge")
      } else if book.store == nil {
        Button("Depoyu yeniden aç") { Task { await book.start() } }
      } else if !book.unlocked {
        Button("Yörünge kilidini aç") { book.authenticate { book.unlocked = true } }
      } else {
        navigation.sheet(item: $book.edit) { item in
          Editor(item: item).modifier(Issue()).overlay {
            #if os(iOS)
              if phase != .active { Color(uiColor: .systemBackground).ignoresSafeArea() }
            #endif
          }
        }
      }
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .disabled(showingOpening)
    .accessibilityHidden(showingOpening)
    .overlay {
      if showingOpening {
        Opening { withAnimation(.easeOut(duration: 0.3)) { launching = false } }
          .transition(.opacity)
      }
    }
    .onAppear { if !showingOpening { launching = false } }
    .onChange(of: reduceMotion) { _, reduced in if reduced { launching = false } }
    .overlay {
      #if os(iOS)
        if phase != .active { Color(uiColor: .systemBackground).ignoresSafeArea() }
      #endif
    }
    .tint(AppColors.accent).modifier(Issue()).preferredColorScheme(AppTheme.scheme(appearance))
    .environment(\.locale, Locale(identifier: "tr_TR")).environment(\.calendar, Calendar.book)
    .environment(\.timeZone, Calendar.book.timeZone)
    .task { await book.start() }
    .onOpenURL { url in
      launching = false
      book.page = url.host == "focus" ? .focus : url.host == "calendar" ? .calendar : .home
    }
    .onChange(of: phase) { _, state in
      #if os(macOS)
        if state == .inactive { left = Date() }
      #else
        if state == .background { left = Date() }
      #endif
      if state == .active, let left {
        if Date().timeIntervalSince(left) >= Double(autoLock) * 60 {
          book.financeOpen = false
          if UserDefaults.standard.bool(forKey: "appLock") { book.unlocked = false }
          if !book.unlocked || book.protected && book.edit?.kind.finance == true { book.edit = nil }
        }
        self.left = nil
        book.updateServices()
      }
    }
  }
  @ViewBuilder var navigation: some View {
    NavigationStack(
      path: Binding(
        get: { book.page == .home ? [Page]() : [book.page] },
        set: { book.page = $0.last ?? .home }
      )
    ) {
      Dashboard().journalPage()
        .navigationDestination(for: Page.self) { page in screen(page) }
        #if os(macOS)
          .toolbar(.visible, for: .windowToolbar)
        #else
          .navigationBarTitleDisplayMode(.inline)
        #endif
    }
    #if os(macOS)
      .frame(minWidth: 740, minHeight: 500)
    #endif
  }
  @ViewBuilder func screen(_ page: Page) -> some View {
    Group {
      switch page {
      case .home: Dashboard()
      case .calendar: Agenda()
      case .inbox:
        Records(kinds: [.task], rows: book.items.filter { $0.kind == .task && $0.date == nil })
      case .education, .language, .graduate, .academic, .fitness, .notes: Library(page: page)
      case .finance: Finance()
      case .stats: Statistics()
      case .focus: Focus()
      case .settings: Preferences()
      case .trash: Trash()
      }
    }.journalPage().navigationTitle(page.rawValue)
      #if os(iOS)
        .toolbar(.visible, for: .navigationBar)
        .navigationBarTitleDisplayMode(.inline)
      #endif
      .toolbar {
        ToolbarItemGroup {
          Button {
            book.new(.task)
          } label: {
            Label("Görev ekle", systemImage: "plus")
          }.accessibilityIdentifier("newTask")
        }
      }
  }
}
